package funkinIE.game;

// camera
import core.graphics.Camera;
import funkinIE.game.controllers.CameraController;
// notes
import funkinIE.game.controllers.notes.NoteController;
// visuals
import core.graphics.sprites.FunkinSprite;
import funkinIE.game.controllers.CharacterController;
import funkinIE.game.controllers.HUDController;
import funkinIE.game.objects.sprites.Stage;
import funkinIE.game.objects.sprites.Character;
// songs
import core.rhythm.DiffsUtils;
import funkinIE.game.audio.SongAudio;
import core.schema.data.song.SongConfig;
import funkinIE.game.controllers.events.EventManager;
import funkinIE.game.objects.Countdown;
// modding
import modding.scripting.external.ExtensionSong;
import flixel.tweens.FlxTween;

class PlayState extends MusicBeatState implements core.schema.interfaces.HotReloading {
	public static var instance:PlayState;

	// cameras
	public var camGame:Camera;
	public var camHUD:Camera;
	public var camOther:Camera;
	public var camSubtitles:Camera;

	public var cameraController:CameraController;

	public var subtitleManager:funkinIE.game.objects.Subtitle;

	/** SONG INFO!
	 * 
	 * There are two variables that contain information about the name of the music
	 * @param SONG  Here you will find all the information from the JSON.
	 * @param songFolder  Here you will find the name of the music folder.
	 * @param curSong  Here is the name of the music within `meta.song`.
	 */
	public static var SONG:SongConfig;

	public var songFolder(default, null):String = 'fresh';
	public var curSong(get, never):String;

	private function get_curSong():String {
		return SONG?.songName ?? SongConfig.getSongName(songFolder);
	}

	public var curDifficulty:Int = 0;

	public var countDown:Countdown;

	// notes
	public var songAudio:SongAudio;
	public var events:EventManager;
	public var noteController:NoteController;
	public var modchartSystem:funkinIE.game.modchart.ModchartSystem;

	// public var windowMod:WindowModManager = null;
	// visuals
	public var chars:CharacterController;
	public var stage:Stage;
	public var controllerHUD:HUDController;

	// configs
	public var playStateConfig:PlayStateConfig; // data for health, strum line, etc

	public var osuMode:Bool = false;

	public var paused:Bool = false;
	public var isRewind:Bool = false;

	var hasEvents:Bool = false;

	public var isInCountdown:Bool = false;

	public static var startTime:Float = 0;

	#if VIDEO_ALLOWED
	public var cutscene:funkinIE.game.objects.cutscenes.Cutscene;
	#end
	public var isInCutscene:Bool = false;

	// loading state
	public var prebuilt:Bool = false;

	var prePhase:Int = 0;

	var songScript:Song = null;

	public function prebuildStep():Bool {
		switch (prePhase++) {
			case 0:
				instance = this;
				if (playStateConfig != null)
					playStateConfig.reset();

				SONG = new SongConfig();
				SONG.configSong(songFolder, DiffsUtils.difficulties[curDifficulty]);
			case 1:
				camGame = new Camera();
				camHUD = new Camera();
				camHUD.bgColor.alpha = 0;
				camOther = new Camera();
				camOther.bgColor.alpha = 0;
				camSubtitles = new Camera();
				camSubtitles.bgColor.alpha = 0;
				cameraController = new CameraController(camGame, camHUD);
				setDiscordPresence();
			case 2:
				subtitleManager = new funkinIE.game.objects.Subtitle();
			case 3:
				cutscene = new funkinIE.game.objects.cutscenes.Cutscene();
				prebuilt = true;
				return true;
		}
		return false;
	}

	public function new(?songFolder:String, ?curDifficulty:Int = 0) {
		super();
		songAudio = new SongAudio();
		events = new EventManager();
		playStateConfig = new PlayStateConfig();
		if (songFolder != null) {
			this.songFolder = songFolder;
		}
		this.curDifficulty = curDifficulty;
	}

	override public function create() {
		instance = this;

		startTime = 0;

		if (FlxG.mouse != null)
			FlxG.mouse.visible = false;

		PlayStateConfig.isPlaying = true;

		if (prebuilt)
			finishPrebuilt();
		else {
			while (!prebuilt)
				prebuildStep();
			finishPrebuilt();
		}
	}

	function finishPrebuilt() {
		#if HSCRIPT_ALLOWED
		startScript();
		script.call("onCreate", []);
		#end

		addCameras();

		add(songAudio);

		loadSong();
		buildStageAndChars();

		controllerHUD = new HUDController(script);
		controllerHUD.cameras = [camHUD];
		add(controllerHUD);

		chars.rating = controllerHUD.combo;

		subtitleManager.cameras = [camSubtitles];
		add(subtitleManager);

		super.create();

		RhythmCore.reset(SONG.bpmSong);
		tracker.reset();

		buildStrumsAndNotes();

		// V-Slice modules set themselves up here, once the strumlines exist -JloorDev
		if (!cutscene.tryPlay(songFolder, 'intro', () -> startCountdown()))
			startCountdown();

		#if HSCRIPT_ALLOWED
		modding.scripting.external.ScriptedVars.gameplayVars(script, this);
		script.call("postCreate", []);
		#end
	}

	inline function setDiscordPresence() {
		#if DISCORD_ALLOWED
		core.api.DiscordAPI.instance.setPresence({
			details: 'Playing: ${curSong}',
			state: 'Difficulty: ' + DiffsUtils.difficulties[curDifficulty].toUpperCase(),
			largeImageKey: "album-volume1"
		});
		#end
	}

	public function addCameras() {
		if (camGame != null)
			FlxG.cameras.reset(camGame);
		if (camHUD != null)
			FlxG.cameras.add(camHUD, false);
		if (camOther != null)
			FlxG.cameras.add(camOther, false);
		if (camSubtitles != null)
			FlxG.cameras.add(camSubtitles, false);
	}

	public function onHotReload():Void {
		#if HSCRIPT_ALLOWED
		if (script != null)
			script.hotReload();
		#end
		if (funkinIE.game.PlayState.instance != null)
			MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(songFolder, curDifficulty));
	}

	function buildStageAndChars():Void {
		#if HSCRIPT_ALLOWED
		script.call("buildStage", []);
		#end

		stage = new Stage(SONG.stage);
		cameraController.defaultZoom = stage.defaultZoom;
		cameraController.stageZoom = stage.defaultZoom;
		if (!osuMode)
			add(stage);

		chars = new CharacterController();
		if (!osuMode)
			stage.charLayer.add(chars);

		for (data in SONG.chars) {
			chars.loadCharacter(data.id, data.name, data.role, stage.charLayer, script);
			var char = cast(chars.get(data.id), Character);
			applyStageProps(char, data.id);
		}

		var opponentData = Lambda.find(SONG.chars, c -> CharacterController.namesOpponent.contains(c.role)) ?? (SONG.chars.length > 0 ? SONG.chars[0] : null);
		if (!cameraController.existsCamEvents) {
			if (opponentData != null)
				cameraController.char = cast(chars.get(opponentData.id), Character);
		}

		#if HSCRIPT_ALLOWED
		script.call("postBuildStage", []);
		#end
	}

	// reapply stage pos + camPos, Change Character resets them -JloorDev
	public function applyStageProps(char:Character, id:String):Void {
		if (char == null || stage == null)
			return;
		stage.applyCharProps(char, id);
		var stageProps = stage.charProps.get(id);
		if (stageProps?.camPos != null) {
			char.cameraOffset.x += stageProps.camPos[0];
			char.cameraOffset.y += stageProps.camPos[1];
		}
	}

	function buildStrumsAndNotes():Void {
		countDown = new Countdown(0, 0, SONG.countdown);

		noteController = new NoteController(SONG, SaveData.data.downscroll, SaveData.data.ghosttaping, script, playStateConfig, songAudio);
		noteController.charController = chars;
		core.ConfigMain.controls.loadPreset(noteController.keys);

		modchartSystem = new funkinIE.game.modchart.ModchartSystem(noteController);
		modchartSystem.cacheStrumBase();

		addStrumAndNotes();

		chars.initControllers(noteController, songAudio, playStateConfig);
	}

	function addStrumAndNotes():Void {
		for (noteControl in [
			noteController.blackBacks,
			noteController.strums,
			noteController.sustains,
			noteController.notes,
			noteController.splashes,
			noteController.holdsplashes
		]) {
			if (noteControl == null)
				continue;
			noteControl.cameras = [camHUD];
			add(noteControl);
		}

		if (modchartSystem != null)
			add(modchartSystem);

		if (SONG != null && SONG.songData != null) {
			if (SONG.songData.notes != null && noteController != null)
				noteController.generateNotes(startTime, SONG);

			hasEvents = SONG.songData.gameplay?.events != null;
			if (hasEvents && events != null) {
				events.loadEvents(SONG.songData.gameplay.events);
				events.updateEvents(0);
				if (startTime > 0) {
					events.applyEventsBefore(startTime);
					tracker.setLastStep(Math.floor(startTime / RhythmCore.stepInMs) - 1);
				}
			}
		}
	}

	// Code Song
	public function loadSong() {
		if (SONG == null || SONG.songData == null)
			return;

		songAudio.loadSong(SONG, SONG.needVoices, endSong);
		songAudio.pauseAll();
		RhythmCore.pause(songAudio);

		if (startTime > 0)
			songAudio.setTime(startTime);
	}

	public function startCountdown() {
		isRewind = false;
		#if HSCRIPT_ALLOWED
		script.call("onCountdown", []);
		#end
		isInCountdown = true;

		var crochet:Float = (60 / SONG.bpmSong) * 1000;
		RhythmCore.songPosition = startTime > 0 ? startTime : -crochet * 4;
		tracker.syncTo();

		countDown.cameras = [camOther];
		countDown.onComplete = initSong;

		if (startTime > 0) {
			countDown.onComplete();
			return;
		}

		add(countDown);

		var skipThis = countDown.skipCountdown;

		if (!skipThis) {
			countDown.onCountdown();
			if (chars != null)
				chars.danceAll();
		} else {
			RhythmCore.songPosition = 0;
			countDown.onComplete();
		}
	}

	public function initSong() {
		isInCountdown = false;
		songAudio.playAll();
		RhythmCore.resume(songAudio);

		if (startTime > 0) {
			songAudio.setTime(startTime);
			RhythmCore.songPosition = startTime;
		}
		#if HSCRIPT_ALLOWED
		script.call("onSongStart", []);
		#end
	}

	var endSongCalled:Bool = false;

	public function endSong() {
		if (endSongCalled)
			return;
		endSongCalled = true;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onSongEndCancel', []))
			return;
		#end

		#if HSCRIPT_ALLOWED
		script.call('onSongEnd', []);
		#end

		cameraController.char = null;

		if (chars.dad != null && chars.boyfriend != null)
			cameraController.centerCamera(chars.dad, chars.boyfriend, true);
		else
			cameraController.isLock = true;

		FlxTween.tween(cameraController.camPoint, {y: cameraController.camPoint.y - 200}, 1, {ease: flixel.tweens.FlxEase.quadOut});

		#if VIDEO_ALLOWED
		var doTransition = () -> {
		#end
			if (!PlayStateConfig.isStoryMode) {
				core.config.SaveScore.saveSong(songFolder, PlayStateConfig.score, curDifficulty);
				new flixel.util.FlxTimer().start(0.9, (_) -> {
					modding.scripting.types.ScriptClass.switchState('ResultScreen');
				});
			} else {
				PlayStateConfig.storyScore += PlayStateConfig.score;
				if (PlayStateConfig.storyPlaylist.length > 0) {
					var nextSong = PlayStateConfig.storyPlaylist[0];
					PlayStateConfig.storyPlaylist.shift();
					new flixel.util.FlxTimer().start(0.9, (_) -> {
						MusicBeatState.switchState(() -> funkinIE.transitions.loading.LoadingState.forSong(nextSong, curDifficulty));
					});
				} else {
					core.config.SaveScore.saveWeek(PlayStateConfig.storyWeekName, PlayStateConfig.storyScore, curDifficulty);
					new flixel.util.FlxTimer().start(0.9, (_) -> {
						PlayStateConfig.isStoryMode = false;
						PlayStateConfig.storyScore = 0;
						modding.scripting.types.ScriptClass.switchState('ResultScreen');
					});
				}
			}
		#if VIDEO_ALLOWED
		};
		if (cutscene == null || !cutscene.tryPlay(songFolder, 'end', doTransition))
			doTransition();
		#end

		#if HSCRIPT_ALLOWED
		script.call('postEndSong', []);
		#end

		PlayStateConfig.blueBalled = 0;
	}

	// Other screens idk
	public function pauseMenu() {
		if (paused)
			return;

		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onPauseCancel', []))
			return;
		#end

		#if VIDEO_ALLOWED
		cutscene?.pause();
		#end

		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		countDown.pause();

		FlxG.sound.pause();
		songAudio.pauseAll();
		RhythmCore.pause(songAudio);
		#if HSCRIPT_ALLOWED
		script.call('onPause', []);
		#end
		
		events?.videos.pause();

		FlxTween.globalManager.forEach((tween:FlxTween) -> {
			if (tween.active) {
				tween.active = false;
			}
		});

		openSubState(new PauseMenuSubstate());

		#if HSCRIPT_ALLOWED
		script.call('postPauseMenu', []);
		#end
	}

	public function isDeath() {
		#if HSCRIPT_ALLOWED
		if (script.callCancellable('onDeath', []))
			return;
		#end

		PlayStateConfig.blueBalled++;

		events?.videos.pause();

		persistentUpdate = false;
		persistentDraw = false;
		paused = true;

		FlxG.sound.music?.stop();
		if (songAudio != null)
			songAudio.stopAll();
		RhythmCore.pause(songAudio);

		openSubState(new GameOverSubstate());
	}

	override public function closeSubState():Void {
		super.closeSubState();
		#if VIDEO_ALLOWED
		cutscene?.resume();
		#end
		paused = false;
		RhythmCore.resume(songAudio);

		#if HSCRIPT_ALLOWED
		script.call('onResume', []);
		#end

		events?.videos.resume();

		FlxTween.globalManager.forEach((tween:FlxTween) -> {
			if (!tween.active)
				tween.active = true;
		});
		songAudio.resumeAll();
		songAudio.resyncVocals();
	}

	override function onFocusLost():Void {
		#if HSCRIPT_ALLOWED
		script.call('onFocusLost', []);
		#end
		pauseMenu();
	}

	override function onFocus():Void {
		#if HSCRIPT_ALLOWED
		script.call('onFocus', []);
		#end

		#if HSCRIPT_ALLOWED
		script.call('postFocus', []);
		#end
	}

	#if HSCRIPT_ALLOWED
	function startScript() {
		initScript();
		script.loadFolder('game/songs/$songFolder/scripts');
		script.loadFolder('game');
		script.executeAll();

		songScript = ExtensionSong.findSongScript(script);
	}
	#end

	public function rewindSong():Void {
		#if HSCRIPT_ALLOWED
		if (script != null) {
			script.call("onDestroy", []);
			script.destroy();
			script = null;
		}
		#end

		core.system.Memory.clearGC();

		FlxTween.globalManager.clear();

		endSongCalled = false;
		isRewind = true;

		cutscene?.destroy();
		cutscene = new funkinIE.game.objects.cutscenes.Cutscene();

		core.graphics.shaders.CustomShader.clearAll();

		songAudio.stopAll();

		if (modchartSystem != null) {
			modchartSystem.destroy();
		}

		if (noteController != null) {
			for (noteControl in [
				noteController.blackBacks,
				noteController.strums,
				noteController.sustains,
				noteController.notes,
				noteController.splashes,
				noteController.holdsplashes
			]) {
				if (noteControl != null)
					remove(noteControl);
			}
			noteController.destroy();
			noteController = null;
		}

		if (events != null) {
			events.destroy();
			events = new EventManager();
		}

		RhythmCore.reset(SONG.bpmSong);
		tracker.reset(); // reset steps and beats

		if (playStateConfig != null)
			playStateConfig.reset();

		#if HSCRIPT_ALLOWED
		startScript();
		script.call("onCreate", []);
		#end

		if (controllerHUD != null) {
			controllerHUD.destroy();
			controllerHUD = null;
			controllerHUD = new HUDController(script);
			controllerHUD.cameras = [camHUD];
			add(controllerHUD);

			chars.rating = controllerHUD.combo;
		}

		#if HSCRIPT_ALLOWED
		script.call('onRewind', []);
		#end

		if (countDown != null) {
			countDown.pause();
			remove(countDown);
			countDown.destroy();
			countDown = null;
		}

		buildStrumsAndNotes();

		if (chars != null)
			chars.resetAll();

		#if HSCRIPT_ALLOWED
		modding.scripting.external.ScriptedVars.gameplayVars(script, this);
		script.call("postCreate", []);
		#end

		startCountdown();

		FlxTween.cancelTweensOf(cameraController);

		#if HSCRIPT_ALLOWED
		script.call('postRewind', []);
		if (stage != null)
			stage.postRewind();
		#end
	}

	override public function update(elapsed:Float) {
		super.update(elapsed);

		if (!paused && !isInCutscene) {
			RhythmCore.songPosition += elapsed * 1000;

			if (!isInCountdown && songAudio != null && songAudio.inst != null && songAudio.inst.playing) {
				final window:Float = 20;

				if (Math.abs(songAudio.inst.time - RhythmCore.songPosition) >= window)
					RhythmCore.songPosition = songAudio.inst.time;
			}
		}

		if (songAudio != null && chars != null && SONG != null)
			songAudio.volumeVocs(SONG, chars.isPlayerMissing(), elapsed);

		if (!paused) {
			if (cameraController != null)
				cameraController.update(elapsed);

			if (noteController != null)
				noteController.update(RhythmCore.songPosition);

			if (playStateConfig != null && playStateConfig.health <= 0)
				isDeath();

			if (hasEvents && events != null)
				events.updateEvents(RhythmCore.songPosition);

			if (chars != null) {
				if (!osuMode)
					chars.isSinging(noteController);

				if (!isInCutscene)
					chars.processInput(noteController, songAudio, playStateConfig);

				if (!osuMode && cameraController != null) {
					if (!cameraController.existsCamEvents) {
						var singing = chars.getActiveSingingChar();
						if (singing != null)
							cameraController.char = singing;
					}
				}
			}
		}

		if (Controls.ACCEPT)
			pauseMenu();

		if (Controls.GAME_DEATH && !isInCountdown)
			isDeath();

		#if HSCRIPT_ALLOWED
		if (script != null && script.hasScripts)
			script.call("postUpdate", [elapsed]);
		#end
	}

	override public function stepHit(step:Int) {
		super.stepHit(step);

		songAudio.resyncVocals();

		#if HSCRIPT_ALLOWED
		if (stage != null)
			stage.onStepHit(step);
		#end
	}

	override public function beatHit(beat:Float) {
		super.beatHit(beat);

		if (cameraController.bopEvery > 0 && beat % cameraController.bopEvery == 0)
			cameraController.bumpZoom();

		if (controllerHUD != null)
			controllerHUD.beatHit(beat);

		if (!osuMode || !paused)
			chars.danceAll();

		if (stage != null)
			stage.onBeatHit(beat);

		#if HSCRIPT_ALLOWED
		script.call('postBeatHit', [beat]);
		#end
	}

	override public function destroy() {
		PlayStateConfig.isPlaying = false;

		if (FlxG.mouse != null)
			FlxG.mouse.visible = true;

		if (camGame != null)
			camGame.destroy();
		if (camHUD != null)
			camHUD.destroy();
		if (camOther != null)
			camOther.destroy();
		if (camSubtitles != null)
			camSubtitles.destroy();

		if (cameraController != null)
			cameraController.destroy();
		if (songAudio != null)
			songAudio.destroy();
		if (chars != null)
			chars.destroy();

		if (countDown != null)
			countDown.destroy();

		if (modchartSystem != null) {
			modchartSystem.destroy();
			modchartSystem = null;
		}

		if (noteController != null)
			noteController.destroy();

		if (events != null)
			events.destroy();

		if (cameraController != null)
			FlxTween.cancelTweensOf(cameraController);

		events = null;

		if (stage != null)
			stage.destroy();

		instance = null;
		chars = null;
		songAudio = null;
		stage = null;

		// cameras
		camGame = null;
		camHUD = null;
		camOther = null;
		camSubtitles = null;

		noteController = null;

		cameraController = null;

		core.graphics.shaders.CustomShader.clearAll();

		if (cutscene != null) {
			cutscene.destroy();
			cutscene = null;
		}

		super.destroy();

		core.system.Memory.clearGlobalCache();
	}
}
