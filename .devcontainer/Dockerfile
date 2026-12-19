# syntax=docker/dockerfile:1
#
# Devcontainer Flutter/Android léger : pas d'émulateur, debug via adb wifi
# sur un appareil physique (adb pair / adb connect depuis le conteneur).

FROM ubuntu:24.04

ENV LANG=C.UTF-8

# Paquets système : un seul RUN pour que le nettoyage réduise vraiment l'image.
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils zip \
      openjdk-17-jdk-headless \
      iputils-ping make sudo \
 && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ubuntu \
 && chmod 0440 /etc/sudoers.d/ubuntu \
 && rm -rf /var/lib/apt/lists/*

USER ubuntu
WORKDIR /home/ubuntu

# Les chemins restent ceux de l'ancien conteneur
# (cf. android/local.properties).
# Les versions (ARG) sont déclarées juste avant l'étape qui les utilise :
# en changer une n'invalide pas le cache des étapes précédentes.
ENV ANDROID_HOME=/home/ubuntu/android-sdk-linux
ENV ANDROID_SDK_ROOT=${ANDROID_HOME} \
    FLUTTER_HOME=${ANDROID_HOME}/flutter
ENV PATH=${PATH}:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${FLUTTER_HOME}/bin

# Flutter SDK.
# L'archive (~770 Mo) est gardée dans un cache BuildKit : elle n'est téléchargée
# qu'une fois, même après un "Rebuild Without Cache". Changer FLUTTER_VERSION /
# FLUTTER_SHA256 suffit pour monter de version (checksums :
# https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json).
# Le cache ne disparaît qu'avec `docker builder prune`.
ARG FLUTTER_VERSION=3.27.2
ARG FLUTTER_SHA256=5ba77ace2b2748a251473a89785e8b8305cefd3e9dafafd7a197cda0b803c55a
RUN --mount=type=cache,target=/tmp/flutter-dl,uid=1000,gid=1000 \
    set -eu; \
    archive="/tmp/flutter-dl/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"; \
    if ! echo "${FLUTTER_SHA256}  ${archive}" | sha256sum -c --status 2>/dev/null; then \
      curl -fSL --retry 3 -o "${archive}" \
        "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"; \
      echo "${FLUTTER_SHA256}  ${archive}" | sha256sum -c -; \
    fi; \
    mkdir -p "${ANDROID_HOME}"; \
    tar -xJf "${archive}" -C "${ANDROID_HOME}"; \
    git config --global --add safe.directory '*'; \
    flutter config --no-analytics --no-cli-animations --no-enable-web --no-enable-linux-desktop; \
    dart --disable-analytics; \
    flutter precache --android; \
    # Inutile pour une appli Android ; re-téléchargé automatiquement si besoin
    # (sans le .stamp, Flutter sait qu'il manque).
    rm -rf "${FLUTTER_HOME}/bin/cache/flutter_web_sdk" "${FLUTTER_HOME}/bin/cache/flutter_web_sdk.stamp"; \
    # Dépendances qui ont servi à compiler l'outil flutter au 1er lancement :
    # plus utiles, et ce dossier est de toute façon remplacé par un volume.
    rm -rf /home/ubuntu/.pub-cache

# Android SDK : outils en ligne de commande + le strict nécessaire au build.
ARG ANDROID_CMDLINE_TOOLS_VERSION=11076708
# Composants que Gradle installerait sinon à chaque nouveau conteneur
# (vérifié avec `flutter build apk` debug et release) :
#  - android-35 : compileSdk par défaut de Flutter 3.27
#  - android-34 : utilisée par au moins un plugin
#  - build-tools 33.0.1 : version par défaut d'AGP 8.1 (android/settings.gradle)
# Pas de NDK : inutile pour ce projet.
ARG ANDROID_PLATFORMS="platforms;android-35 platforms;android-34"
ARG ANDROID_BUILD_TOOLS_VERSION=33.0.1
RUN set -eu; \
    curl -fsSL --retry 3 -o /tmp/cmdline-tools.zip \
      "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMDLINE_TOOLS_VERSION}_latest.zip"; \
    unzip -q /tmp/cmdline-tools.zip -d /tmp; \
    mkdir -p "${ANDROID_HOME}/cmdline-tools"; \
    mv /tmp/cmdline-tools "${ANDROID_HOME}/cmdline-tools/latest"; \
    rm /tmp/cmdline-tools.zip; \
    yes | sdkmanager --licenses > /dev/null; \
    sdkmanager --install \
      platform-tools \
      ${ANDROID_PLATFORMS} \
      "build-tools;${ANDROID_BUILD_TOOLS_VERSION}" \
      > /dev/null

# Dossiers montés en volumes nommés (docker-compose.yml) : on les crée ici pour
# qu'ils appartiennent à ubuntu et non à root.
RUN mkdir -p /home/ubuntu/.gradle /home/ubuntu/.pub-cache /home/ubuntu/.android
