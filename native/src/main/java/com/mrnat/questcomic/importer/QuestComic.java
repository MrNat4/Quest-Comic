package com.mrnat.questcomic.importer;

import android.app.Activity;
import android.content.ClipData;
import android.content.ContentResolver;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.SystemClock;
import android.provider.OpenableColumns;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.RejectedExecutionException;

/**
 * One batch at a time. The UI thread owns picker requests. The I/O worker
 * owns the queue. Godot acknowledges each file after validating it, so at
 * most one private staging file exists even for a large multiple selection.
 */
public final class QuestComic extends GodotPlugin {
    private static final long MAX_BYTES = (1L << 32) - 1;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private volatile String status = "";
    private volatile boolean cancelled;
    private volatile boolean destroyed;
    private int request = 0x4300;
    private int waiting = -1;
    private final List<Uri> sources = new ArrayList<>();
    private int index;
    private volatile File stage;

    public QuestComic(Godot godot) { super(godot); }

    @Override public String getPluginName() { return "QuestComic"; }

    @UsedByGodot public String external_path() {
        File root = getContext().getExternalFilesDir(null);
        return root == null ? "" : root.getAbsolutePath();
    }

    @UsedByGodot public String import_status() { return status; }

    @UsedByGodot public void begin_import(String privatePath, boolean scan, boolean multiple) {
        status = "";
        if (destroyed) {
            end("Storage is unavailable.");
            return;
        }
        cancelled = false;
        stage = new File(privatePath);
        if (scan) {
            enqueue(this::scanFolder);
        } else {
            runOnHostThread(() -> choose(multiple));
        }
    }

    @UsedByGodot public void cancel_import() {
        cancelled = true;
        if (destroyed) return;
        runOnHostThread(() -> {
            if (cancelled && waiting != -1) {
                waiting = -1;
                end("Selection cancelled.");
            }
        });
    }

    @UsedByGodot public void next_import() {
        status = "";
        enqueue(this::copyNext);
    }

    @Override public void onMainDestroy() {
        destroyed = true;
        cancelled = true;
        worker.shutdownNow();
    }

    private void enqueue(Runnable operation) {
        try {
            worker.execute(operation);
        } catch (RejectedExecutionException duringShutdown) {
            end("Storage is unavailable.");
        }
    }

    private void choose(boolean multiple) {
        Activity activity = getActivity();
        if (cancelled || destroyed) {
            end("Selection cancelled.");
            return;
        }
        if (activity == null) {
            end("Picker unavailable. Use the Import folder.");
            return;
        }
        // Providers classify CBZ as ZIP, comic, or arbitrary binary data.
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                .setType("*/*")
                .putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple);
        if (++request > 0x4fff) request = 0x4300;
        waiting = request;
        try {
            activity.startActivityForResult(intent, waiting);
        } catch (RuntimeException unavailable) {
            waiting = -1;
            end("Picker unavailable. Use the Import folder.");
        }
    }

    @Override public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != waiting || waiting == -1 || destroyed) return;
        waiting = -1;
        if (cancelled || resultCode != Activity.RESULT_OK || data == null) {
            end("Selection cancelled.");
            return;
        }
        ArrayList<Uri> selected = new ArrayList<>();
        ClipData clip = data.getClipData();
        if (clip != null) {
            for (int i = 0; i < clip.getItemCount(); ++i) {
                selected.add(clip.getItemAt(i).getUri());
            }
        } else {
            selected.add(data.getData());
        }
        // Reserve file: URIs for files enumerated by our own folder scan.
        selected.removeIf(uri -> uri == null || !"content".equals(uri.getScheme()));
        if (selected.isEmpty()) {
            end("No readable selection. Use the Import folder.");
            return;
        }
        enqueue(() -> {
            sources.clear();
            sources.addAll(selected);
            index = 0;
            copyNext();
        });
    }

    private void scanFolder() {
        try {
            File folder = getContext().getExternalFilesDir("Import");
            File[] files = folder == null ? null : folder.listFiles(file ->
                    file.isFile() && !file.isHidden() && isComic(file.getName()));
            if (files == null || files.length == 0) {
                end(files == null ? "Import folder unavailable." : "No CBZ files in Import.");
                return;
            }
            Arrays.sort(files);
            sources.clear();
            for (File file : files) sources.add(Uri.fromFile(file));
            index = 0;
            copyNext();
        } catch (SecurityException denied) {
            end("Cannot access the Import folder.");
        }
    }

    private static boolean isComic(String name) {
        return name != null && name.toLowerCase(Locale.ROOT).endsWith(".cbz");
    }

    private void copyNext() {
        if (cancelled || index >= sources.size()) {
            sources.clear();
            end("");
            return;
        }
        Uri uri = sources.get(index++);
        String item = index + "/" + sources.size();
        String name = "File " + item;
        try {
            ContentResolver resolver = getContext().getContentResolver();
            File manual = "file".equals(uri.getScheme()) ? new File(uri.getPath()) : null;
            long expected = -1;
            if (manual != null) {
                name = manual.getName();
                expected = manual.length();
            } else {
                String[] columns = {OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE};
                try (Cursor c = resolver.query(uri, columns, null, null, null)) {
                    if (c != null && c.moveToFirst()) {
                        int label = c.getColumnIndex(columns[0]);
                        int size = c.getColumnIndex(columns[1]);
                        if (label != -1 && !c.isNull(label)) name = c.getString(label);
                        if (size != -1 && !c.isNull(size)) expected = c.getLong(size);
                    }
                }
            }
            if (!isComic(name)) {
                publish("skip", "Choose a file named *.cbz.", "", "");
                return;
            }
            if (expected > MAX_BYTES) throw new IOException("Archive exceeds ZIP32 limit.");
            String id;
            try (InputStream input = manual != null
                    ? new FileInputStream(manual) : resolver.openInputStream(uri)) {
                if (input == null) throw new IOException("File unavailable.");
                id = stream(input, expected, item);
            }
            publish("staged", "Indexing " + item, name, id);
        } catch (IOException | NoSuchAlgorithmException | RuntimeException error) {
            String reason = error instanceof IOException ? error.getMessage() : "Access failed.";
            publish("skip", name + " • " + reason, "", "");
        }
    }

    private String stream(InputStream input, long expected, String item)
            throws IOException, NoSuchAlgorithmException {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        long total = 0;
        long nextUpdate = 0;
        byte[] buffer = new byte[256 * 1024];
        try (FileOutputStream output = new FileOutputStream(stage)) {
            while (!cancelled) {
                int length = input.read(buffer);
                if (length < 0) break;
                total += length;
                if (total > MAX_BYTES) throw new IOException("Archive exceeds ZIP32 limit.");
                output.write(buffer, 0, length);
                digest.update(buffer, 0, length);
                long now = SystemClock.elapsedRealtime();
                if (now >= nextUpdate) {
                    String amount = expected > 0 ? (100 * total / expected) + "%"
                            : (total >> 20) + " MiB";
                    publish("copy", "Copying " + item + " • " + amount, "", "");
                    nextUpdate = now + 200;
                }
            }
            if (cancelled) throw new IOException("Cancelled.");
            if (total == 0 || (expected > 0 && expected != total)) {
                throw new IOException("Empty or incomplete copy.");
            }
            output.getFD().sync();
        }
        StringBuilder hex = new StringBuilder(64);
        for (byte b : digest.digest()) hex.append(String.format(Locale.ROOT, "%02x", b & 255));
        return hex.toString();
    }

    private void end(String message) { publish("done", message, "", ""); }

    private void publish(String state, String message, String name, String id) {
        try {
            status = new JSONObject().put("state", state).put("message", message)
                    .put("name", name).put("id", id).toString();
        } catch (JSONException impossible) {
            throw new AssertionError(impossible);
        }
    }
}
