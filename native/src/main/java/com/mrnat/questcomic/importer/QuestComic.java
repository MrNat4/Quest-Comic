package com.mrnat.questcomic.importer;

import android.app.Activity;
import android.content.ClipData;
import android.content.Intent;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.provider.DocumentsContract;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.RejectedExecutionException;

/** One worker owns the queue and waits for Godot to acknowledge each item.
 * The only write target is the fixed app-private staging file, after consent. */
public final class QuestComic extends GodotPlugin {
    private static final long MAX_BYTES = (1L << 32) - 1;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private volatile String status = "";
    private volatile boolean cancelled;
    private volatile boolean destroyed;
    private int request = 0x4300;
    private int waiting = -1;
    private LocalSources sources;
    private int index;
    private String mode;
    private File stage;
    private String expectedId;

    // Missing ABI support must never disable ZIP, images or the picker.
    private static final boolean ARCHIVE_READER = loadReader();
    private static boolean loadReader() {
        try {
            System.loadLibrary("qcarchive");
            return true;
        } catch (LinkageError unavailable) { return false; }
    }

    private static native byte[] unpack(int fd, int ordinal, int length);

    /** Called from a Godot import/page worker. Each call borrows a separate
     * read-only descriptor, including for persisted SAF tree children. */
    @UsedByGodot public byte[] archive_item(String path, int ordinal, int length) {
        if (!ARCHIVE_READER) return new byte[0];
        try (ParcelFileDescriptor file = path.startsWith("content://")
                ? getContext().getContentResolver().openFileDescriptor(Uri.parse(path), "r")
                : ParcelFileDescriptor.open(new File(path), ParcelFileDescriptor.MODE_READ_ONLY)) {
            if (file != null) return unpack(file.getFd(), ordinal, length);
        } catch (IOException | RuntimeException | LinkageError unavailable) {
            // Unsupported, disconnected or non-seekable source. The caller
            // keeps the old records and can suggest an explicit offline copy.
        }
        return new byte[0];
    }

    public QuestComic(Godot godot) { super(godot); }

    @Override public String getPluginName() { return "QuestComic"; }

    @UsedByGodot public String external_path() {
        File root = getContext().getExternalFilesDir(null);
        return root == null ? "" : root.getAbsolutePath();
    }

    @UsedByGodot public String import_status() { return status; }
    @UsedByGodot public String library_folders() { return LocalSources.folders(getContext()); }

    @UsedByGodot public void forget_folder(String uri) {
        status = "";
        enqueue(() -> {
            new LocalSources(getContext(), () -> false).forget(uri);
            end("Access released. Existing reading records kept.");
        });
    }

    @UsedByGodot public void begin_import(String privatePath, String operation) {
        status = "";
        if (destroyed) { end("Storage unavailable."); return; }
        cancelled = false;
        mode = operation;
        stage = new File(privatePath);
        index = 0;
        sources = new LocalSources(getContext(), () -> cancelled);
        if ("scan".equals(mode) || "refresh".equals(mode)) {
            enqueue(() -> {
                if ("refresh".equals(mode)) sources.refresh();
                sources.manual(getContext().getExternalFilesDir("Import"), 0);
                next();
            });
        } else {
            runOnHostThread(this::choose);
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
        enqueue(this::next);
    }

    @UsedByGodot public void copy_confirmed() {
        status = "";
        enqueue(() -> {
            if (cancelled || expectedId == null) { next(); return; }
            describe(sources.books.get(index - 1), true);
        });
    }

    @Override public void onMainDestroy() {
        destroyed = true;
        cancelled = true;
        worker.shutdownNow();
    }

    private void enqueue(Runnable operation) {
        try {
            worker.execute(() -> {
                try { operation.run(); }
                catch (RuntimeException e) { end("Storage access failed. Reselect the folder."); }
            });
        } catch (RejectedExecutionException duringShutdown) {
            end("Storage is unavailable.");
        }
    }

    private void choose() {
        Activity activity = getActivity();
        if (cancelled || destroyed) { end("Selection cancelled."); return; }
        if (activity == null) { end(LocalSources.PICKER_HELP); return; }
        boolean tree = "folder".equals(mode);
        Intent intent = new Intent(tree ? Intent.ACTION_OPEN_DOCUMENT_TREE : Intent.ACTION_OPEN_DOCUMENT)
                .addFlags(LocalSources.READ | Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                .putExtra(Intent.EXTRA_LOCAL_ONLY, true);
        if (tree) {
            intent.addFlags(Intent.FLAG_GRANT_PREFIX_URI_PERMISSION)
                    .putExtra(DocumentsContract.EXTRA_INITIAL_URI, DocumentsContract.buildDocumentUri(
                            "com.android.externalstorage.documents", "primary:Comics"));
        } else {
            intent.addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                    .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, "multiple".equals(mode));
        }
        if (++request > 0x4fff) request = 0x4300;
        waiting = request;
        try {
            activity.startActivityForResult(intent, waiting);
        } catch (RuntimeException unavailable) {
            waiting = -1;
            end(LocalSources.PICKER_HELP);
        }
    }

    @Override public void onMainActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != waiting || waiting == -1 || destroyed) return;
        waiting = -1;
        if (cancelled || resultCode != Activity.RESULT_OK || data == null) {
            end("Selection cancelled. If no picker appeared use Scan Import.");
            return;
        }
        List<Uri> selected = new ArrayList<>();
        ClipData clip = data.getClipData();
        if (clip != null) {
            for (int i = 0; i < clip.getItemCount(); ++i) selected.add(clip.getItemAt(i).getUri());
        } else selected.add(data.getData());
        selected.removeIf(uri -> uri == null || !"content".equals(uri.getScheme()));
        if (selected.isEmpty()) { end(LocalSources.PICKER_HELP); return; }
        enqueue(() -> {
            if ("folder".equals(mode)) sources.tree(selected.get(0), true);
            else sources.files(selected, "offline".equals(mode));
            next();
        });
    }

    private void next() {
        expectedId = null;
        if (cancelled || index >= sources.books.size()) {
            String message = sources.books.isEmpty() ? "No supported comics found." : "";
            if (sources.unavailable > 0) message += " Some paths unavailable. Reselect the folder.";
            if (sources.unsupported > 0) message += " Unsupported selections skipped.";
            if (sources.temporary) message += " Temporary access. Reselect after restart.";
            sources = null;
            end(message.trim());
            return;
        }
        describe(sources.books.get(index++), false);
    }

    private void describe(LocalSources.Book book, boolean copying) {
        String item = index + "/" + sources.books.size();
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            JSONArray names = new JSONArray(), paths = new JSONArray();
            long total = 0;
            long nextUpdate = 0;
            byte[] buffer = new byte[128 * 1024];
            boolean album = book.files.size() > 1;
            if (album) digest.update("Quest Comic album v1".getBytes(StandardCharsets.UTF_8));
            if (copying && (book.images || index < 1)) throw new IOException("Invalid copy request.");
            try (FileOutputStream output = copying ? new FileOutputStream(stage) : null) {
                for (LocalSources.Page page : book.files) {
                    if (cancelled) throw new IOException("Cancelled.");
                    if (!book.images && page.size > MAX_BYTES) throw new IOException("4 GiB archive limit exceeded.");
                    if (book.images) { names.put(page.name); paths.put(page.path); }
                    MessageDigest part = album ? MessageDigest.getInstance("SHA-256") : digest;
                    long bytes = 0;
                    try (InputStream input = sources.open(page)) {
                        while (!cancelled) {
                            int length = input.read(buffer);
                            if (length < 0) break;
                            bytes += length;
                            total += length;
                            if (bytes > MAX_BYTES) throw new IOException("File too large.");
                            if (copying) output.write(buffer, 0, length);
                            part.update(buffer, 0, length);
                            long now = SystemClock.elapsedRealtime();
                            if (now >= nextUpdate) {
                                String amount = !album && page.size > 0 ? (100 * bytes / page.size) + "%"
                                        : (total >> 20) + " MiB";
                                publish("progress", (copying ? "Copying " : "Checking ") + item + " · " + amount);
                                nextUpdate = now + 200;
                            }
                        }
                    }
                    if (cancelled) throw new IOException("Cancelled.");
                    if (page.size > 0 && bytes != page.size) throw new IOException("Incomplete read.");
                    if (album) {
                        digest.update(page.name.getBytes(StandardCharsets.UTF_8));
                        digest.update((byte) 0);
                        digest.update(part.digest());
                    }
                }
                if (total == 0) throw new IOException("Empty file.");
                if (copying) output.getFD().sync();
            }
            StringBuilder hex = new StringBuilder(64);
            for (byte b : digest.digest()) hex.append(String.format(Locale.ROOT, "%02x", b & 255));
            String id = hex.toString();
            if (copying && !id.equals(expectedId)) throw new IOException("Source changed. Try again.");
            boolean confirm = !copying && !book.images && ("offline".equals(mode)
                    || (!book.persistent && !"folder".equals(mode)));
            expectedId = confirm ? id : null;
            status = new JSONObject().put("state", confirm ? "confirm" : "staged")
                    .put("message", "Indexing " + item).put("id", id).put("name", book.name)
                    .put("size", total).put("path", book.location).put("images", book.images)
                    .put("names", names).put("paths", paths).put("private", copying)
                    .put("requested", "offline".equals(mode)).toString();
        } catch (IOException | NoSuchAlgorithmException | JSONException | RuntimeException error) {
            publish("skip", book.name + " · " + (error instanceof IOException ? error.getMessage() : "Access failed."));
        }
    }

    private void end(String message) { publish("done", message); }

    private void publish(String state, String message) {
        try {
            status = new JSONObject().put("state", state).put("message", message).toString();
        } catch (JSONException impossible) {
            throw new AssertionError(impossible);
        }
    }
}
