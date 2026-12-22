#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$HOME/.gradle/init.d"
cat > "$HOME/.gradle/init.d/cortex-mirror.gradle" <<'GRADLE'
def centralMirror = 'https://maven-central.storage-download.googleapis.com/maven2/'
// Include Flutter's Gradle plugin build, which resolves Kotlin separately.
beforeSettings { settings ->
    settings.pluginManagement.repositories.maven { url = centralMirror }
    settings.dependencyResolutionManagement.repositories.maven { url = centralMirror }
}
settingsEvaluated { settings ->
    settings.pluginManagement.repositories.gradlePluginPortal()
}
beforeProject { project ->
    project.buildscript.repositories.maven { url = centralMirror }
    // Flutter forbids adding repositories to its included project.
    project.repositories.withType(org.gradle.api.artifacts.repositories.MavenArtifactRepository).all { repo ->
        if (repo.url.host == 'repo.maven.apache.org') repo.setUrl(centralMirror)
    }
}
GRADLE
