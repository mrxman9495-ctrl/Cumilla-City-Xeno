using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using System.IO;

[InitializeOnLoad]
public static class XenoProjectSetup
{
    static XenoProjectSetup()
    {
        EditorApplication.delayCall += EnsureMainScene;
    }

    private static void EnsureMainScene()
    {
        const string folder = "Assets/Scenes";
        const string scenePath = folder + "/Main.unity";
        if (!Directory.Exists(folder)) Directory.CreateDirectory(folder);

        if (!File.Exists(scenePath))
        {
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            EditorSceneManager.SaveScene(scene, scenePath);
            Debug.Log("XENO: Created starter Main scene.");
        }

        var scenes = new EditorBuildSettingsScene[]
        {
            new EditorBuildSettingsScene(scenePath, true)
        };
        EditorBuildSettings.scenes = scenes;
        PlayerSettings.productName = "CUMILLA CITY";
        PlayerSettings.companyName = "XENO";
        PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
        PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android, ScriptingImplementation.IL2CPP);
        PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
        AssetDatabase.Refresh();
    }
}
