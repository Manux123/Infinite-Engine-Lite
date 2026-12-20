package funkinIE.game.objects.sprites.notes;

import sys.FileSystem;
import core.assets.Library;

// Note skins as one package per name: game/noteskins/<skin>/ holds strumnotes, splashes, holdsplashes and, optional,
// popups (rating and combo images) and countdown. -JloorDev
class NoteSkins {
	public static inline final DEFAULT:String = 'default';

	static var converted:Map<String, Dynamic> = new Map();

	public static function read(skin:String, part:String):Dynamic {
		if (skin == null || skin == '')
			skin = DEFAULT;

		return FormatJson.readJson(Paths.getPath('game/noteskins/$skin/$part/$part', 'json'));
	}

	public static function exists(skin:String):Bool
		return read(skin, 'strumnotes') != null;

	public static function imageFolder(skin:String, part:String):String {
		return 'game/noteskins/$skin/$part/';
	}

	public static function list():Array<String> {
		var folder = '${Library.baseFolder}/game/noteskins';
		var names:Array<String> = [];
		if (!Paths.exists(folder) || !FileSystem.isDirectory(folder))
			return ['default'];
		for (name in FileSystem.readDirectory(folder))
			if (!names.contains(name) && Paths.exists('$folder/$name/strumnotes.json'))
				names.push(name);
		names.sort(Reflect.compare);
		return names;
	}
}
