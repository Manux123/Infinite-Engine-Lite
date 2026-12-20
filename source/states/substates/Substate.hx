package states.substates;

class Substate extends flixel.FlxSubState {
	override function destroy() {
		core.system.Memory.clearGC();
		super.destroy();
	}
}
