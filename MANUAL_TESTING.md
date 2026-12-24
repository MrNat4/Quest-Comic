# Quest 3 manual checks

The following v0.3.0 checks require a real headset. Desktop simulations cannot verify tracking, picker behavior or thermal performance.

Use [BUILD.md](BUILD.md) for the local export, import folder and JSON transfer steps. Start with disposable copies of comics you can identify by sight. Keep originals and a separate backup off the headset. Record the commit, Quest OS version, file name, steps and observed result for each failure.

## First five minutes

1. Update over v0.2.0 or preview 1. Open an existing comic and check its page, gap, offsets, bookmarks and notes.
2. Set the gap to 0 mm. Compare the center seam, outer edges and small text at Off and 4× MSAA while moving your head slightly.
3. Hold the right trigger with each grip separately. Twist your wrist while moving the book. Check that its angle and size stay fixed.
4. Select **Physical**. Inspect the rear cover, rotate the book through a full turn and press **A**. Check the same reading position and pose.
5. Turn forward and back through numbered spreads. Open a second archive format. Suspend, resume and restart the app.

## Prepare a small collection

Use ordinary ZIP archives with a `.cbz` extension. Put a large number on each test image and a thin border around all four edges.

| Book | Contents |
| --- | --- |
| Order | In `Chapter 1/`, include `10.WebP`, `2.PNG`, `11.bmp`, `1.jpg` and `3.JPEG`. Add `__MACOSX/a.jpg`, `.hidden.jpg`, `thumbnail.png`, `.DS_Store`, an empty folder and `ComicInfo.xml`. |
| Pairs | Nine numbered portraits of slightly different proportions. Also make a separate book with page 4 replaced by a landscape image. |
| Damaged | Invalid image bytes named `1.jpg` and `3.png`, with readable pages 2 and 4. Also prepare a truncated ZIP, a metadata-only archive and a book with no decodable images. |
| Large | Several hundred pages with fine lettering. Include a separate mixed book with a page over 8,192 pixels on one edge and normal pages on either side. |

Include a renamed, byte-identical copy of Order and enough distinct readable books to scroll beyond four library rows.

## Upgrade and storage

- [ ] Export your v0.2.0 progress and keep it off the headset. Record a nonzero book gap and the global gap. Update in place to v0.3.0 (version code 4). Verify both saved gaps before changing any settings. Open an existing private comic without a picker grant. Confirm the page, saved view, offset adjustments, bookmarks and notes.
- [ ] Add shared Comics and a second folder. Try ZIP and CBZ, individual images and a numbered loose-image subfolder. Reboot, add a new book to each, then refresh. Check whether both grants survive on this OS version. If the picker is missing try the USB procedure.
- [ ] Check space before and after linking a large archive. Expect previews and metadata only. Request an **Offline copy**, verify the size and explanation, cancel it, then repeat and confirm. Check the private copy works without the source.
- [ ] Release one folder in **Library storage**. Check the other still works. Missing books should retain their progress and annotations. Reselect the same folder and open a bookmark.
- [ ] Lower the preview limit, clear the cache and refresh. Verify source hashes and reading records remain intact. Revisit bookmarked pages and check preview regeneration.

## Startup and import

- [ ] Launch Quest Comic offline. Look for a floating library on black with no floor or scenery. If Quest Photo is installed, confirm that the two apps have separate launcher entries.
- [ ] Aim with each hand and select with its trigger. Open **Settings → Controls reference** and use B to go back. Check text clarity, pointer alignment at the corners and one activation per pull.
- [ ] Under **Add comics**, cancel the system picker, then choose Order. Try **Choose multiple** where supported. Check progress and the final counts. If the picker is unavailable, check for a useful message and use the USB fallback.
- [ ] Copy a CBZ to the [Import folder](BUILD.md#usb-fallback-when-the-picker-is-unavailable), then **Scan Import**. Repeat the scan and try the renamed copy. Expect one entry per unique archive. Check that all original files remain unchanged.
- [ ] Cancel a large transfer, then retry. Completed books should remain usable, with no partial book listed. Import the damaged and empty samples alongside a valid file. Check for clear errors, continued processing and a cover from page 2 of Damaged.
- [ ] Scroll with both sticks and the list buttons. Search for part of a title in a different case, clear the search and cycle all four sorts. Check titles, covers, counts, **Recent only** and **Continue reading** after opening several books.

## New archive formats

- [ ] Use the same numbered images in ordinary CBZ, unencrypted CBR/RAR and RAR5, CB7/7z with LZMA2, and CBT/plain TAR. Check the first preview, natural ordering, last-page jump and reverse navigation. Compare archive contents and modification times before and after.
- [ ] Try selected files, a persisted folder, USB Import and a confirmed offline copy. For each format, relaunch and jump from a note or bookmark. Record any provider that cannot seek.
- [ ] Try a solid RAR5 or 7z and jump between the first and last spread. Measure waits and responsiveness. Confirm the previous spread stays visible during decoding. Switch books during a slow request and watch for stale frames.
- [ ] Try truncated and encrypted archives, non-image entries and a TAR with a symbolic link. Check that unsupported books are skipped, no source files change, and a valid book opens afterward.

## Geometry and movement

- [ ] With disposable fresh app data on a separate test installation, verify a 0 mm default. Keep the installation containing your reading records intact.
- [ ] Fix the page size, distance, lighting and view. In **Settings → Display and movement** compare Off, 2×, 4× and 8×. Look straight ahead, then tilt the book about 30°. Bob your head a few millimeters and check the center and outer edges separately at 0 mm and 10 mm. Compare artwork sharpness and text legibility. Record requested MSAA and measured frame rate if available.
- [ ] Repeat with all three reading surfaces. Watch for a bright gap, flickering overlap or missing triangles at the spine. Check room-scale movement and sustained frame rate after 15 minutes. Reduce requested MSAA if the frame rate dips. Hardware may limit the effective sample count.
- [ ] Try smoothing Off, 12, 24 and 40 ms with identical slow and quick motions. Evaluate jitter while holding still, delay on direction changes and stopping on release. Test sensitivity at 50%, 100% and 150%.
- [ ] Use the right trigger with each gripping hand in turn. Move on all three axes and twist the controller. Return to free rotation, add the other grip to resize, then release one hand. Watch for jumps. Check that left-trigger zoom and all left-grip shortcuts still work. Open a menu and verify trigger selection cannot move the book.

## Covers, opening and animated turns

- [ ] Compare a thin issue and a long volume at equal height. Inspect the spine, paper edge and back. In two-page mode, check that paper transfers from right to left as you advance and reverses for manga. Vary center fold and curvature independently. Try both at zero.
- [ ] Record page, completion status, angle and zoom midway through a book. Inspect each cover, rotate by hand, press **X**, then **A**. Confirm the original reading view returns and the book remains incomplete. Repeat with a custom cover pair, a landscape rear image, a plain rear board and a one-image book.
- [ ] Suspend or exit during rear inspection. Reopen with **Continue reading** and verify that the saved page still matches. Try global **Closed** and per-book **First page** on different books. Test **Default**, **Resume**, **Resume saved**, hidden pages, first/last jumps and a direct note jump.
- [ ] On numbered portraits with no hidden pages, select **Fit page**, **Two pages** and **Slow**. Turn from 1–2 to 3–4. Look for 2 on the outgoing face and 3 on its reverse, then check the opposite direction and right-to-left mode. Interrupt a turn, change modes and compare all speeds with **Instant**. Test automatic single-page and zoomed fallbacks.
- [ ] Check silence with sound disabled. Test a short local WAV using [the controls guide](CONTROLS.md#book-and-covers). Confirm missing, invalid and oversized files leave reading usable. View **Settings → Third-party licenses** and check the archive notices.

## Reading and controls

- [ ] In single-page mode, Order should contain exactly five images in the sequence 1, 2, 3, 10, 11. Use A forward and X back. Check both ends, the brief page number and the absence of persistent rays or menus.
- [ ] Flick the right stick left and right. Hold it to one side, then return to center and flick again. Expect one turn per flick. Resize vertically and curve the stick sideways before release. Check for accidental turns.
- [ ] Press B for the reader and Y for the library. Try scrolling, pressing A and X, and holding a trigger as a menu closes. The page and view should stay put during menu interaction.
- [ ] Try **Previous**, **Next**, **Jump to page** and the slider followed by **Go to page**. Check page 1, the last page and invalid numbers. A one-page book should remain readable at both ends.
- [ ] Use **Fit page** to inspect every border. Try **Fit width** on a portrait. Hold the left trigger and move the right stick vertically to zoom, then pan on both axes with the left stick. Click the right stick to restore fit. Check aspect ratio and small lettering.
- [ ] Hold the left grip and move the right stick vertically for distance, horizontally for roll. Release the grip before centering the stick. The book should neither resize nor turn. Hold the right grip to move and rotate, then release. Move your head to check that the book stays in place.
- [ ] Click the left stick while seated, standing and reclining. Check placement along the current viewing direction, including looking upward. Left grip + B should restore the full default view.
- [ ] Turn through Damaged in both directions. Pages 1 and 3 should report an unreadable page, with pages 2 and 4 still reachable. Check the same behavior for the oversized page.
- [ ] Turn rapidly through Large, jump far ahead, then switch books during a load. Look for tracking stalls, blank transitions, obsolete images replacing the final selection or crashes after repeated use. The previous image should stay visible while a new one loads.

## Comfort and page options

- [ ] Move and rotate with each grip alone. Squeeze both and change hand spacing while keeping the midpoint fixed. Release each hand in turn. Look for jumps, stretching or unexpected zoom. Test left-grip shortcuts immediately afterward.
- [ ] Adjust tilt in **Settings → Reading comfort** and check that the bottom moves toward you. Recenter and restart. Adjust indicator position, font style, size, duration, opacity and color. Disable page numbers, then verify end-of-book and bookmark messages remain.
- [ ] Bookmark page 4. Set pages 2 and 8 as covers, skip outside them and hide 4. Check adjacent turns in both directions, including offsets and manga order. Inspect the front thumbnail. Select the bookmark, confirm page 4 appears, then resume skipping. Restore original pages and verify the offset is still present.

## Spreads and alignment

- [ ] On Pairs, choose **Two pages**, cover alone off and **Reset alignment**. Expect 1–2, 3–4, 5–6, 7–8 and 9 alone. Set the gap to zero, then increase it. Both images should retain their proportions and share a common height.
- [ ] At 1–2 choose **Offset +1**. Step backward to 1 alone and forward through 2–3, 4–5 and 6–7. At 2–3 try **Offset −1**. Check that every page is reachable.
- [ ] Reset, then apply +1 at 5–6. Check 1–2, 3–4, 5 alone, 6–7 and 8–9 in both directions. Reopen the comic and revisit both sides of the change. Reset alignment and test **Cover alone** independently.
- [ ] Try right-to-left reading. Check that the earlier page appears on the right, stick flicks reverse direction and A still advances. In **Automatic**, check that landscape page 4 appears alone when approached from either direction and by direct jump.

## Bookmarks, notes and index

- [ ] Use left grip + A twice on one page. Check the temporary add and remove messages. Bookmark both sides of a spread through the menu. Add titles and descriptions, then rename one via **Edit**. Left grip + X should show the current book's bookmarks with the correct thumbnails.
- [ ] Add two notes to one page. Try caps, symbols, spaces, newlines, cursor movement and backspace. Save, edit and cancel another edit with B. Check **Comic notes** and confirm that the page artwork is unchanged.
- [ ] Add entries in a second book. Open **Master index** from the library and with left grip + Y. Check previews, dates and page numbers. Filter by type and comic, cycle all four sorts and search for words in comic titles, entry titles and note bodies.
- [ ] Change reading direction, pairing and mode. Select entries and check the actual numbered page. Follow two index jumps across books, then use **Back to previous reading position** twice to retrace the original positions.
- [ ] Cancel deletion, then delete one bookmark and one note. Check that unrelated entries remain. Cancel library removal, then confirm it for one book. Verify the source file and index entries survive. Reimport identical bytes and open the old entries again.

## Persistence and recovery

- [ ] Reach the last page, then go back. The current position should change while completion and furthest progress remain. Set different views and modes in two books. Change defaults in Settings and import a new comic. Check that existing books retain their settings.
- [ ] Pause through the system menu immediately after a turn, then resume. Repeat while the picker is open. Check tracking, menu input and progress. Use **Exit**, relaunch and inspect both books, including gap, alignment, direction, zoom, pan, size, distance, rotation and annotations.
- [ ] Follow [Back up and restore](BUILD.md#back-up-and-restore). Keep an untouched export off-device. Change progress, edit an entry later and add another book. Import the earlier backup. Matching progress should revert while the newer annotation and unrelated book remain. A truncated copy of the JSON should be rejected without replacing valid data.
- [ ] With disposable data, close the app from the system during a save and reopen. Check for the last complete state or a recovery message. On a later update, install over the existing package using the same signing key and check the private library and records again.
