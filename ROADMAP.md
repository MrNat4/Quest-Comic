# Quest Comic roadmap

These ideas are for releases after v0.2.0. They do not imply a delivery date. Remote storage has high priority. Experimental work comes last.

## Remote storage · high priority

- Support Windows shares and NAS devices over SMB, WebDAV and Nextcloud servers, Google Drive, Dropbox and Microsoft OneDrive. Evaluate additional providers as needed.
- Browse remote comics in the native Quest Comic library alongside local books. Keep source access read-only.
- Download on demand and stream parts of archives when the provider and format support it. Let readers set cache limits and choose which books to keep available offline. Avoid redundant permanent copies.

## Library organization

- Read ComicInfo.xml metadata and infer missing details from filenames and folders. Allow manual corrections without modifying source comics. Organize by publisher, series, year, issue and other fields.
- Retain the list and let readers switch between browsing interfaces. Offer a rotating cover carousel inspired by classic emulator frontends, with a yellow highlight around the selected top-center cover.
- Let readers pick a series, then a year, then an issue. Represent each year with its January cover or the earliest available issue. Offer a random cover on each visit, a persistent random pick and a manually chosen cover.
- Offer a magazine rack with three rows of four issues. Add more racks as the collection grows.
- Support user-supplied category images and transparent PNG artwork. Do not distribute unauthorized publisher logos.

## Comic presentation

- Bring the selected cover toward the reader as the surrounding covers recede. Center the closed front cover vertically.
- Let the reader flip the book over to see the rear cover, or view the exterior spread with the rear cover on the left and the front cover on the right.
- Animate the opening book so the spine moves to the center. Let the reader adjust the opening tilt. Return to the previous library position on closing.

## Accessibility

- Let the reader point to magnify a speech bubble or narration box. Recognize the text with OCR and read the chosen bubble or box aloud on a button press.
- Offer selectable text-to-speech voices, speed and volume, with optional synchronized highlighting.
- Support bare-hand tracking and gesture controls while retaining controller alternatives.

## Advanced image filters

- Add optional, nondestructive GPU filters, disabled by default. Allow immediate comparison with the original artwork.
- Include grayscale, brightness, contrast, saturation, hue and white balance adjustments, yellowed paper correction, sharpening and halftone descreening.
- Simulate vintage printing with adjustable dots, paper texture, fading, ink bleeding and color misalignment.
- Offer vintage era presets, custom presets and overrides for a series or individual comic.

## Audio and environments

- Offer optional fan sounds, white noise, rain, library ambience and comic convention ambience. Use commercially compatible public-domain or CC0 audio.
- Support local music playback and playlists, layered sounds with independent volume controls and optional page-turn sounds.
- Offer solid colors, custom images and passthrough backgrounds, plus customizable virtual reading rooms.
- Add vintage spinning comic racks that readers can turn with controllers and eventually by hand.
- Let readers virtually tear out a page or spread to display as a wall poster while keeping the original intact. Support personal photographs and artwork, custom frames, tape, pins and frameless presentation.
- Save room decorations across sessions, referencing the original source images where practical.

## Platform support

- Explore Windows PCVR, SteamVR, standalone and streamed use on Steam Frame, and other compatible OpenXR headsets.
- Maintain a shared portable codebase. Isolate storage providers, controller mappings and platform integrations so each platform can share the reader.

## Commercial distribution

- Evaluate commercial compatibility before adding dependencies. Maintain a third-party license inventory and include required copyright and license notices in distributions.
- Consider verified public-domain sample comics. Check rights for all bundled assets and exclude unauthorized copyrighted material.

## Experimental · lowest priority

- Explore automatic stereoscopic comic conversion with independent depth estimates for each panel. Keep lettering flat and readable over depth-enhanced artwork. Consider optional companion depth maps generated on a PC.
- Investigate automatic speaker identification and character-specific narration voices.
