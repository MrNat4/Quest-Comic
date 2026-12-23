package com.mrnat.questcomic.importer;

import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.database.Cursor;
import android.net.Uri;
import android.provider.DocumentsContract;
import android.provider.DocumentsContract.Document;
import android.provider.OpenableColumns;

import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.function.BooleanSupplier;

/** Read-only providers. Each directory containing loose pages is one book.
 * Only paths obtained from the picker or the app's own drop folder are opened. */
final class LocalSources {
    static final String PICKER_HELP = "Picker unavailable. Use USB and Scan Import.";
    static final int READ = Intent.FLAG_GRANT_READ_URI_PERMISSION;
    private static final int MAX_ITEMS = 50000;
    private final ContentResolver resolver;
    private final SharedPreferences roots;
    private final BooleanSupplier stop;
    private final Set<String> visited = new HashSet<>();
    private int seen;
    int unavailable;
    int unsupported;
    boolean temporary;
    final List<Book> books = new ArrayList<>();

    static final class Page {
        final String path, name;
        final long size;
        Page(String path, String name, long size) {
            this.path = path;
            this.name = name;
            this.size = size;
        }
    }

    static final class Book {
        final String name;
        final String location;
        final boolean images;
        final boolean persistent;
        final List<Page> files;
        Book(String name, String location, boolean images, boolean persistent, List<Page> files) {
            this.name = name;
            this.location = location;
            this.images = images;
            this.persistent = persistent;
            this.files = files;
        }
    }

    LocalSources(Context context, BooleanSupplier stop) {
        resolver = context.getContentResolver();
        roots = context.getSharedPreferences("library-trees", Context.MODE_PRIVATE);
        this.stop = stop;
    }

    static String folders(Context context) {
        return new JSONObject(context.getSharedPreferences("library-trees", Context.MODE_PRIVATE)
                .getAll()).toString();
    }

    void forget(String uri) {
        if (!roots.contains(uri)) return;
        roots.edit().remove(uri).apply();
        try {
            resolver.releasePersistableUriPermission(Uri.parse(uri), READ);
        } catch (RuntimeException alreadyRevoked) { /* Keep the metadata. */ }
    }

    private boolean persist(Uri uri) {
        try {
            resolver.takePersistableUriPermission(uri, READ);
            return true;
        } catch (RuntimeException denied) {
            temporary = true;
            return false;
        }
    }

    InputStream open(Page page) throws IOException {
        if (page.path.startsWith("/")) return new FileInputStream(page.path);
        InputStream stream = resolver.openInputStream(Uri.parse(page.path));
        if (stream == null) throw new IOException("File unavailable.");
        return stream;
    }

    void files(List<Uri> selected, boolean offline) {
        String[] columns = {OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE};
        for (Uri uri : selected) {
            if (stop.getAsBoolean() || ++seen > MAX_ITEMS) break;
            try (Cursor c = resolver.query(uri, columns, null, null, null)) {
                if (c == null || !c.moveToFirst()) { unavailable++; continue; }
                String name = c.getString(c.getColumnIndexOrThrow(columns[0]));
                int column = c.getColumnIndex(columns[1]);
                long size = column < 0 || c.isNull(column) ? -1 : c.getLong(column);
                if (name == null || !(archive(name) || (!offline && image(name)))) {
                    unsupported++;
                    continue;
                }
                boolean permanent = !offline && persist(uri);
                addSingle(new Page(uri.toString(), name, size), permanent);
            } catch (RuntimeException denied) { unavailable++; }
        }
    }

    void refresh() {
        for (String tree : roots.getAll().keySet()) {
            if (stop.getAsBoolean()) return;
            tree(Uri.parse(tree), false);
        }
    }

    void tree(Uri tree, boolean authorize) {
        try {
            String id = DocumentsContract.getTreeDocumentId(tree);
            String label = id.replace("primary:", "");
            if (label.isEmpty()) label = "Selected folder";
            boolean persistent = !authorize || persist(tree);
            if (authorize && persistent) roots.edit().putString(tree.toString(), label).apply();
            walk(tree, id, new File(label).getName(), persistent, 0);
        } catch (RuntimeException denied) { unavailable++; }
    }

    private void walk(Uri tree, String id, String label, boolean permanent, int depth) {
        if (depth > 24 || seen >= MAX_ITEMS) { unavailable++; return; }
        Uri folder = DocumentsContract.buildDocumentUriUsingTree(tree, id);
        if (!visited.add(folder.toString())) return;
        List<Page> images = new ArrayList<>();
        List<String[]> children = new ArrayList<>();
        Uri list = DocumentsContract.buildChildDocumentsUriUsingTree(tree, id);
        String[] fields = {Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME,
                Document.COLUMN_MIME_TYPE, Document.COLUMN_SIZE};
        try (Cursor c = resolver.query(list, fields, null, null, null)) {
            if (c == null) { unavailable++; return; }
            int doc = c.getColumnIndexOrThrow(fields[0]);
            int title = c.getColumnIndexOrThrow(fields[1]);
            int type = c.getColumnIndexOrThrow(fields[2]);
            int length = c.getColumnIndex(fields[3]);
            while (!stop.getAsBoolean() && c.moveToNext()) {
                if (++seen > MAX_ITEMS) { unavailable++; return; }
                String key = c.getString(doc), name = c.getString(title);
                if (ignore(name) || key == null) continue;
                if (Document.MIME_TYPE_DIR.equals(c.getString(type))) {
                    children.add(new String[]{key, name});
                } else {
                    String path = DocumentsContract.buildDocumentUriUsingTree(tree, key).toString();
                    add(new Page(path, name, length < 0 || c.isNull(length) ? -1 : c.getLong(length)),
                            permanent, images);
                }
            }
        } catch (RuntimeException denied) { unavailable++; return; }
        album(folder.toString(), label, images, permanent);
        for (String[] child : children) {
            if (stop.getAsBoolean() || seen >= MAX_ITEMS) break;
            walk(tree, child[0], child[1], permanent, depth + 1);
        }
    }

    void manual(File folder, int depth) {
        if (folder == null || depth > 24) { unavailable++; return; }
        try {
            File[] files = folder.listFiles();
            if (files == null) { unavailable++; return; }
            List<Page> images = new ArrayList<>();
            for (File file : files) {
                if (stop.getAsBoolean()) return;
                if (++seen > MAX_ITEMS) { unavailable++; return; }
                if (ignore(file.getName()) || !file.getCanonicalFile().equals(file)) continue;
                if (file.isDirectory()) manual(file, depth + 1);
                else if (file.isFile()) add(new Page(file.getPath(), file.getName(), file.length()),
                        true, images);
            }
            album(folder.getPath(), folder.getName(), images, true);
        } catch (IOException | SecurityException denied) { unavailable++; }
    }

    private void add(Page page, boolean permanent, List<Page> images) {
        if (archive(page.name)) addSingle(page, permanent);
        else if (image(page.name)) images.add(page);
    }

    private void addSingle(Page p, boolean permanent) {
        books.add(new Book(p.name, p.path, image(p.name), permanent,
                java.util.Collections.singletonList(p)));
    }

    private void album(String path, String name, List<Page> images, boolean persistent) {
        if (images.isEmpty()) return;
        if (images.size() > 20000) { unsupported++; return; }
        // Stable identity independent of provider enumeration order. The reader
        // performs natural display sorting with the same rules as ZIP pages.
        images.sort(Comparator.comparing(p -> p.name));
        books.add(new Book(name, path, true, persistent, images));
    }

    private static boolean ignore(String name) {
        if (name == null || name.isEmpty() || name.startsWith(".")) return true;
        switch (name.toLowerCase(Locale.ROOT)) {
            case "__macosx": case "thumbs": case "thumbnails": case "metadata": case "@eadir":
                return true;
            default: return false;
        }
    }

    private static boolean archive(String name) {
        String lower = name.toLowerCase(Locale.ROOT);
        return lower.endsWith(".cbz") || lower.endsWith(".zip")
                || lower.endsWith(".cbr") || lower.endsWith(".rar")
                || lower.endsWith(".cb7") || lower.endsWith(".7z")
                || lower.endsWith(".cbt") || lower.endsWith(".tar");
    }

    private static boolean image(String name) {
        return name.matches("(?i).*\\.(jpg|jpeg|png|bmp|webp)$");
    }
}
