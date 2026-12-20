package core.assets;

import haxe.io.Path;
import sys.FileSystem;
import core.system.Memory;

class Library {
	public static var baseFolder:String = "assets";

	private static final IGNORED_DIRS:Array<String> = ['__MACOSX'];

	public static function initPaths():Void {
		#if android
		var externalBase = extension.androidtools.content.Context.getExternalFilesDir();
		if (externalBase == null || externalBase == '') {
			externalBase = '/sdcard/Android/data/com.infiniteTeam.infiniteEngine/files';
		}

		baseFolder = Path.join([externalBase, 'assets']);

		ensureDirectory(baseFolder);

		Console.log('Android paths - base: $baseFolder');
		#end
	}

	public static function findLib(file:String):Null<String> {
		@:privateAccess {
			if (Memory.pathCache.exists(file))
				return Memory.pathCache.get(file);
			if (Memory.persistentPathCache.exists(file))
				return Memory.persistentPathCache.get(file);
		}

		var basePath = Path.join([baseFolder, file]);
		if (Paths.exists(basePath)) {
			@:privateAccess Memory.persistentPathCache.set(file, basePath);
			return basePath;
		}
		return null;
	}

	private static function ensureDirectory(path:String):Void {
		if (Paths.exists(path))
			return;
		try {
			FileSystem.createDirectory(path);
		} catch (e:Dynamic) {
			Console.log('Could not create $path: $e', true);
		}
	}
}
