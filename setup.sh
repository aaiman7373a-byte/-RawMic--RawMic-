mkdir -p app/src/main/java/com/rawmic/xposed
mkdir -p app/src/main/assets
mkdir -p app/src/main/res/values

cat << 'EOF' > settings.gradle
rootProject.name = "RawMic"
include ':app'
EOF

cat << 'EOF' > build.gradle
buildscript {
    repositories { google(); mavenCentral() }
    dependencies { classpath 'com.android.tools.build:gradle:8.1.4' }
}
allprojects {
    repositories { google(); mavenCentral(); maven { url 'https://xposed.info' } }
}
EOF

cat << 'EOF' > app/build.gradle
plugins { id 'com.android.application' }
android {
    namespace 'com.rawmic.xposed'
    compileSdk 34
    defaultConfig {
        applicationId "com.rawmic.xposed"
        minSdk 26
        targetSdk 34
        versionCode 1
        versionName "1.0"
    }
}
dependencies {
    compileOnly 'de.robv.android.xposed:api:82'
}
EOF

cat << 'EOF' > app/src/main/AndroidManifest.xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://android.com">
    <application android:label="RawMic Xposed">
        <meta-data android:name="xposedmodule" android:value="true" />
        <meta-data android:name="xposeddescription" android:value="Force Raw Unprocessed Mic and Disable Echo/Noise Cancellation" />
        <meta-data android:name="xposedminversion" android:value="82" />
    </application>
</manifest>
EOF

cat << 'EOF' > app/src/main/assets/xposed_init
com.rawmic.xposed.MainHook
EOF

cat << 'EOF' > app/src/main/java/com/rawmic/xposed/MainHook.java
package com.rawmic.xposed;

import android.media.AudioManager;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.media.audiofx.AutomaticGainControl;
import android.media.audiofx.NoiseSuppressor;
import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XC_MethodReplacement;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

public class MainHook implements IXposedHookLoadPackage {
    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) throws Throwable {
        XposedBridge.hookAllConstructors(AudioRecord.class, new XC_MethodHook() {
            @Override
            protected void beforeHookedMethod(MethodHookParam param) {
                if (param.args.length > 0 && param.args[0] instanceof Integer) {
                    int source = (int) param.args[0];
                    if (source == MediaRecorder.AudioSource.VOICE_COMMUNICATION || source == MediaRecorder.AudioSource.MIC || source == MediaRecorder.AudioSource.VOICE_RECOGNITION) {
                        param.args[0] = MediaRecorder.AudioSource.UNPROCESSED;
                    }
                }
            }
        });

        try {
            Class<?> builderClass = XposedHelpers.findClass("android.media.AudioRecord$Builder", lpparam.classLoader);
            XposedHelpers.findAndHookMethod(builderClass, "setAudioSource", int.class, new XC_MethodHook() {
                @Override
                protected void beforeHookedMethod(MethodHookParam param) {
                    param.args[0] = MediaRecorder.AudioSource.UNPROCESSED;
                }
            });
        } catch (Throwable ignored) {}

        XposedHelpers.findAndHookMethod(AudioManager.class, "setMode", int.class, new XC_MethodHook() {
            @Override
            protected void beforeHookedMethod(MethodHookParam param) {
                if ((int) param.args[0] == AudioManager.MODE_IN_COMMUNICATION) {
                    param.args[0] = AudioManager.MODE_NORMAL;
                }
            }
        });

        XposedHelpers.findAndHookMethod(AcousticEchoCanceler.class, "create", int.class, XC_MethodReplacement.returnConstant(null));
        XposedHelpers.findAndHookMethod(NoiseSuppressor.class, "create", int.class, XC_MethodReplacement.returnConstant(null));
        XposedHelpers.findAndHookMethod(AutomaticGainControl.class, "create", int.class, XC_MethodReplacement.returnConstant(null));
    }
}
EOF
