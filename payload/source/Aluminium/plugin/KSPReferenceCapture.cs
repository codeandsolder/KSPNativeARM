using System;
using System.IO;
using UnityEngine;

[KSPAddon(KSPAddon.Startup.Instantly, true)]
public sealed class KSPReferenceCapture : MonoBehaviour
{
    private string directory;
    private string request;
    private string autoLoadSave;
    private GameScenes scene = (GameScenes)(-1);
    private int captureFrame = -1;

    private void Awake()
    {
        DontDestroyOnLoad(gameObject);
        directory = Environment.GetEnvironmentVariable("ALUMINIUM_CAPTURE_DIR");
        request = Environment.GetEnvironmentVariable("ALUMINIUM_CAPTURE_REQUEST");
        autoLoadSave = Environment.GetEnvironmentVariable("ALUMINIUM_AUTOLOAD_SAVE");
    }

    private void LateUpdate()
    {
        CaptureRequest();
        CaptureScene();
        AutoLoadSave();
    }

    private void CaptureRequest()
    {
        if (string.IsNullOrEmpty(directory) || string.IsNullOrEmpty(request) || !File.Exists(request))
            return;
        var name = Path.GetFileName(File.ReadAllText(request).Trim());
        File.Delete(request);
        if (name.Length != 0)
            Capture(name);
    }

    private void CaptureScene()
    {
        if (string.IsNullOrEmpty(directory))
            return;
        if (scene != HighLogic.LoadedScene)
        {
            scene = HighLogic.LoadedScene;
            captureFrame = Time.frameCount + 360;
        }
        if (captureFrame < 0 || Time.frameCount < captureFrame)
            return;
        Capture(scene + ".png");
        captureFrame = -1;
    }

    private void Capture(string name)
    {
        Directory.CreateDirectory(directory);
        ScreenCapture.CaptureScreenshot(Path.Combine(directory, name));
    }

    private void AutoLoadSave()
    {
        if (string.IsNullOrEmpty(autoLoadSave) || HighLogic.LoadedScene != GameScenes.MAINMENU || captureFrame >= 0)
            return;
        var save = autoLoadSave;
        autoLoadSave = null;
        var game = GamePersistence.LoadGame("persistent", save, true, false);
        if (game == null)
            return;
        HighLogic.CurrentGame = game;
        GamePersistence.UpdateScenarioModules(game);
        game.startScene = GameScenes.SPACECENTER;
        GameEvents.onGameStatePostLoad.Fire(game.config);
        HighLogic.SaveFolder = save;
        game.Start();
    }
}
