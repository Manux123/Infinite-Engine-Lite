package modding.scripting.interp;

import hxscript.Environment;
import hxscript.Module;
import hxscript.types.IScriptedType;
import modding.scripting.ScriptModule;

class ScriptEnvironment extends Environment {
	public var scriptFolders:Array<String> = [];

	override public function resolve(path:String):IScriptedType {
		var found = super.resolve(path);
		if (found != null)
			return found;

		var filePath = importPathToFile(path);
		if (filePath != null && Paths.exists(filePath)) {
			ScriptModule.loadModule(filePath, path);
			return super.resolve(path);
		}

		return null;
	}

	public function importPathToFile(importPath:String):Null<String> {
		var reload = importPath.replace('.', '/') + '.hx';

		for (folder in scriptFolders) {
			var path = '$folder/$reload';
			if (Paths.exists(path))
				return path;
		}

		return null;
	}
}
