package funkinIE.game.objects.sprites;

import flixel.FlxBasic;
import core.graphics.sprites.FunkinSprite;
import core.schema.data.game.objects.StageData;
import flixel.group.FlxGroup.FlxTypedGroup;
#if HSCRIPT_ALLOWED
import modding.scripting.ScriptHandler;
#end

class Stage extends FlxTypedGroup<FlxBasic> {
	var stage:String = 'stage';

	public var defaultZoom(get, never):Float;

	function get_defaultZoom()
		return stageData?.defaultZoom ?? 1.0;

	public var stageData:StageData;
	public var elements:Array<FunkinSprite> = [];
	public var charProps:Map<String, StageElement> = [];
	public var hideGF:Bool = false;

	public var objectMap:Map<String, FunkinSprite> = new Map();

	public var charLayer:FlxTypedGroup<FlxBasic> = new FlxTypedGroup();

	#if HSCRIPT_ALLOWED
	public var stageScript:ScriptHandler;
	#end

	public function new(stage:String) {
		super();
		this.stage = stage;
		#if HSCRIPT_ALLOWED
		initStageScript();
		#end
		createStage();
	}

	public function getBF():Dynamic
		return getCharacterByRole('bf');

	public function getDad():Dynamic
		return getCharacterByRole('dad');

	public function getGF():Dynamic
		return getCharacterByRole('gf');

	#if HSCRIPT_ALLOWED
	function initStageScript():Void {
		stageScript = new ScriptHandler(this);
		stageScript.load(Paths.getPath('game/stages/$stage/$stage', 'script'));
		stageScript.executeAll();
		stageScript.call('onCreate', []);
	}
	#end

	public function createStage() {
		// hardcoder reference!1
		switch (stage) {
			default:
				stageData = StageDataConfig.parseStageData(stage);
				if (stageData == null)
					return;

				if (stageData.elements == null) {
					Console.log('Stage: WARNING: "$stage" is not a stage format the engine reads, using stage', true);
					stage = 'stage';
					stageData = FormatJson.readJson('${core.assets.Library.baseFolder}/game/stages/stage/stage.json');
					if (stageData == null || stageData.elements == null) {
						stageData = null;
						return;
					}
				}

				hideGF = stageData.hideGF ?? false;
				var charLayerAdded = false;

				for (element in stageData.elements) {
					var type:String = Std.string(element.type ?? 'sprite');

					if (type == 'character') {
						if (!charLayerAdded) {
							add(charLayer);
							charLayerAdded = true;
						}
						if (element.id != null)
							charProps.set(element.id, element);
					} else
						createElement(element);
				}

				#if HSCRIPT_ALLOWED
				stageScript.call('postCreate', []);
				#end
		}
	}

	public function getCharacterByRole(role:String):Null<Character> {
		var ctrl = funkinIE.game.PlayState.instance?.chars;
		if (ctrl == null)
			return null;
		if (funkinIE.game.controllers.CharacterController.namesPlayer.contains(role))
			return ctrl.boyfriend;
		if (funkinIE.game.controllers.CharacterController.namesOpponent.contains(role))
			return ctrl.dad;
		if (funkinIE.game.controllers.CharacterController.namesGf.contains(role))
			return ctrl.gf;

		for (m in charLayer.members) {
			var c = Std.downcast(m, Character);
			if (c != null && c.id == role)
				return c;
		}
		return null;
	}

	public function applyCharProps(char:FunkinSprite, id:String) {
		var props = charProps.get(id);
		if (props == null) {
			Console.log('Not exist chars $id', true);
			return;
		}

		if (props.position != null) {
			var x = props.position[0];
			var y = props.position[1];
			var body = Std.isOfType(char, Character) ? cast(char, Character).layers[0] : null;
			if (props.anchorFeet == true && body != null) {
				x -= body.width * 0.5;
				y -= body.height;
			}
			char.setPosition(char.x + x, char.y + y);
		}

		if (props.alpha != null && Std.isOfType(char, Character))
			for (layer in cast(char, Character).layers)
				layer.alpha = props.alpha;
	}

	function createElement(element:StageElement) {
		var type:String = Std.string(element.type ?? 'sprite');
		switch (type) {
			case 'animated' | 'sprite':
				var sprite:FunkinSprite;
				sprite = new FunkinSprite();
				sprite.loadProps(element.props, 'game/stages');
				elements.push(sprite);
				add(sprite);

				if (element.props?.name != null)
					objectMap.set(element.props.name, sprite);

			case 'backdrop':
				var sprite = new core.graphics.sprites.FunkinBackdrop(0, 0);
				sprite.loadProps(element.props, 'game/stages');
				if (element.props.velocityX != null)
					sprite.velocityX = element.props.velocityX;
				if (element.props.velocityY != null)
					sprite.velocityY = element.props.velocityY;
				if (element.props.repeatX != null)
					sprite.repeatX = element.props.repeatX;
				if (element.props.repeatY != null)
					sprite.repeatY = element.props.repeatY;
				elements.push(sprite);
				add(sprite);

				if (element.props?.name != null)
					objectMap.set(element.props.name, sprite);
			case 'graphic' | 'solid':
				var sprite:FunkinSprite = new FunkinSprite();
				sprite.loadSolidGraphic(element.props);
				elements.push(sprite);
				add(sprite);

				if (element.props?.name != null)
					objectMap.set(element.props.name, sprite);

			case 'sound':
				if (element.audio?.path != null)
					core.schema.data.extensions.AudioData.AudioConfig.playElementAudio(element.audio, 'game/stages/');
			default:
				Console.log('Element Type Unknown $type', true);
		}
	}

	public function getObject(name:String):FunkinSprite {
		return objectMap.get(name);
	}

	public function postRewind():Void {
		#if HSCRIPT_ALLOWED
		if (stageScript.hasScripts)
			stageScript.call('postRewind', []);
		#end
	}

	override public function update(elapsed:Float):Void {
		super.update(elapsed);

		#if HSCRIPT_ALLOWED
		if (stageScript.hasScripts)
			stageScript.call('onUpdate', [elapsed]);
		#end
	}

	public function onBeatHit(beat:Float):Void {
		#if HSCRIPT_ALLOWED
		stageScript.call('onBeatHit', [beat]);
		#end
	}

	public function onStepHit(step:Int):Void {
		#if HSCRIPT_ALLOWED
		stageScript.call('onStepHit', [step]);
		#end
	}

	override public function destroy() {
		#if HSCRIPT_ALLOWED
		stageScript.call('onDestroy', []);
		stageScript.destroy();
		stageScript = null;
		#end
		if (objectMap != null) {
			objectMap.clear();
			objectMap = null;
		}
		for (element in elements)
			element.destroy();
		elements = null;
		charProps = null;
		charLayer.destroy();
		charLayer = null;
		super.destroy();
	}
}
