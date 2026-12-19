on run argv
	if (count of argv) is not 2 then error "Usage: osascript illustrator.applescript lookup|apply <PostScript-name>"
	set actionName to item 1 of argv
	set fontName to item 2 of argv
	if actionName is not in {"lookup", "apply"} then error "Expected lookup or apply"
	if fontName is "" then error "Expected a PostScript font name"
	repeat with fontCharacter in characters of fontName
		if contents of fontCharacter is not in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_." then error "Use an ASCII PostScript name with letters, digits, hyphens, underscores or periods"
	end repeat

	set js to "(function () {
        var font;
        try {
            font = app.textFonts.getByName('" & fontName & "');
        } catch (error) {
            return 'missing';
        }
        if ('" & actionName & "' === 'lookup') return font.name;
        var document = app.documents.add();
        try {
            var frame = document.textFrames.add();
            frame.contents = 'A';
            frame.textRange.characterAttributes.textFont = font;
            return frame.textRange.characterAttributes.textFont.name;
        } finally {
            document.close(SaveOptions.DONOTSAVECHANGES);
        }
    })()"

	with timeout of 15 seconds
		tell application "Adobe Illustrator" to do javascript js
	end timeout
end run
