# VoxtralPTT — Roadmap

Feuille de route complète, du PoC actuel jusqu'à une app distribuable et multi-plateforme.

**Légende complexité :** S = quelques heures · M = 1-2 jours · L = 3-5 jours · XL = 1-2 semaines

---

## Phase 0 — PoC (actuel)

> Objectif : valider le pipeline complet push-to-talk → transcription → paste.

### 0.1 Setup Python
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Créer le venv Python et installer les dépendances (`requirements.txt`) | S | — |
| Vérifier que `voxmlx` charge le modèle `mlx-community/Voxtral-Mini-4B-Realtime-2602-4bit` | S | 0.1.1 |
| Tester la capture mic avec `sounddevice` (script standalone) | S | — |
| Valider la transcription d'un fichier WAV pré-enregistré | S | 0.1.2 |
| Tester le protocole stdin/stdout manuellement (echo "START" / "STOP") | S | 0.1.4 |

### 0.2 Setup Swift
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Build du projet SwiftPM (`swift build`) | S | — |
| Vérifier l'apparition de l'icône menu bar | S | 0.2.1 |
| Tester le lancement du subprocess Python depuis Swift | S | 0.2.1 |
| Vérifier la réception du message `READY` | S | 0.2.3 |
| Tester le global hotkey (Right ⌥) dans différentes apps | S | 0.2.2 |

### 0.3 Validation end-to-end
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Test complet : hold Right ⌥ → parler → release → texte collé | M | 0.1, 0.2 |
| Vérifier le paste via CGEvent dans TextEdit, Terminal, VS Code, navigateur | M | 0.3.1 |
| Vérifier la restauration du presse-papier après paste | S | 0.3.1 |
| Accorder les permissions mic + accessibility manuellement | S | — |

---

## Phase 1 — Stabilisation

> Objectif : rendre l'app fiable pour un usage quotidien.

### 1.1 Gestion d'erreurs robuste
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Gérer le cas où Python n'est pas installé / mauvais path | S | Phase 0 |
| Gérer le cas où `voxmlx` / `sounddevice` ne sont pas installés | S | Phase 0 |
| Afficher les erreurs dans le menu bar (tooltip ou sous-menu) | S | Phase 0 |
| Gérer le cas où aucun microphone n'est disponible | S | Phase 0 |
| Timeout sur le chargement du modèle (afficher un message après 60s) | S | Phase 0 |

### 1.2 Crash recovery du subprocess
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Détecter la terminaison inattendue du process Python (`terminationHandler`) | M | Phase 0 |
| Reconnexion automatique avec backoff exponentiel (1s, 2s, 4s, max 30s) | M | 1.2.1 |
| Limiter le nombre de tentatives de reconnexion (max 5), puis état d'erreur | S | 1.2.2 |
| Notification utilisateur en cas de crash récurrent | S | 1.2.3 |

### 1.3 Lifecycle propre
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Graceful shutdown : `QUIT` → attendre la terminaison → `SIGTERM` → `SIGKILL` | M | Phase 0 |
| Nettoyer les fichiers WAV temporaires au shutdown et en cas de crash | S | Phase 0 |
| Gérer la fermeture pendant une transcription en cours | S | 1.3.1 |
| S'assurer qu'un seul instance de VoxtralPTT tourne (lock file ou `NSRunningApplication`) | M | Phase 0 |

### 1.4 Logging
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Ajouter `os.Logger` côté Swift avec catégories (bridge, hotkey, paste) | S | Phase 0 |
| Ajouter logging Python avec `logging` module vers stderr | S | Phase 0 |
| Rediriger stderr du subprocess vers les logs Swift | S | 1.4.1, 1.4.2 |
| Option pour activer le mode verbose via env var `VOXTRAL_DEBUG=1` | S | 1.4.3 |

### 1.5 Timeout de transcription
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Timeout configurable (défaut 30s) sur la transcription | S | Phase 0 |
| Retour à l'état `ready` en cas de timeout avec message d'erreur | S | 1.5.1 |
| Limiter la durée d'enregistrement max (défaut 120s) pour éviter les OOM | S | Phase 0 |

---

## Phase 2 — UX

> Objectif : rendre l'app agréable à utiliser au quotidien.

### 2.1 Feedback sonore
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Son court au début de l'enregistrement (bip aigu) via `NSSound` ou `AVAudioPlayer` | S | Phase 1 |
| Son court à la fin de l'enregistrement (bip grave) | S | 2.1.1 |
| Son de succès quand le texte est collé | S | 2.1.1 |
| Son d'erreur en cas de problème | S | 2.1.1 |
| Option pour désactiver les sons | S | 2.1.1 |

### 2.2 Floating overlay
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Fenêtre flottante (NSPanel, level `.floating`, non-activating) | M | Phase 1 |
| Afficher "Recording…" avec animation pulsante pendant l'enregistrement | M | 2.2.1 |
| Afficher "Transcribing…" avec spinner pendant la transcription | S | 2.2.1 |
| Afficher le texte transcrit brièvement (2s) avant de disparaître | S | 2.2.1 |
| Positionner l'overlay près du curseur ou en bas-centre de l'écran | M | 2.2.1 |
| Option pour désactiver l'overlay | S | 2.2.1 |

### 2.3 Animation menu bar
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Animation pulsante de l'icône pendant l'enregistrement (alternance mic.circle / mic.circle.fill) | M | Phase 1 |
| Animation de rotation/pulsation pendant la transcription | S | 2.3.1 |

### 2.4 Preferences window
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Fenêtre de préférences SwiftUI (Settings scene ou NSWindow) | M | Phase 1 |
| Choix du hotkey : UI pour capturer une combinaison de touches | L | 2.4.1 |
| Choix du modèle MLX (dropdown avec les modèles disponibles) | M | 2.4.1 |
| Choix de la langue de transcription (auto, fr, en, etc.) | S | 2.4.1 |
| Toggle sons on/off | S | 2.4.1 |
| Toggle overlay on/off | S | 2.4.1 |
| Toggle "démarrer au login" | M | 2.4.1 |
| Persistance des préférences via `UserDefaults` | S | 2.4.1 |

### 2.5 Onboarding permissions
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Détecter si la permission microphone est accordée (`AVCaptureDevice.authorizationStatus`) | S | Phase 1 |
| Détecter si la permission accessibility est accordée (`AXIsProcessTrusted()`) | S | Phase 1 |
| Fenêtre d'onboarding guidée avec instructions step-by-step | M | 2.5.1, 2.5.2 |
| Bouton "Ouvrir Préférences Système" pour chaque permission manquante | S | 2.5.3 |
| Re-vérification automatique après retour de Préférences Système | S | 2.5.3 |

---

## Phase 3 — Performance

> Objectif : minimiser la latence end-to-end et optimiser l'utilisation mémoire.

### 3.1 Benchmark latence
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Mesurer la latence de chaque étape : stop recording → save WAV → transcription → paste | M | Phase 1 |
| Instrumenter le code Python avec des timestamps dans les logs | S | 3.1.1 |
| Instrumenter le code Swift (temps entre STOP envoyé et TEXT reçu) | S | 3.1.1 |
| Établir une baseline de latence sur M2 Max | S | 3.1.2, 3.1.3 |

### 3.2 Quantization exploration
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Tester le modèle en bf16 : qualité vs latence vs mémoire | M | 3.1 |
| Tester en 4-bit (actuel) : mesurer la dégradation de qualité | M | 3.1 |
| Tester en 6-bit si disponible | M | 3.1 |
| Tester en 8-bit si disponible | M | 3.1 |
| Documenter les résultats dans un tableau comparatif | S | 3.2.1-3.2.4 |

### 3.3 Préchargement et cache du modèle
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Lancer le chargement du modèle en background dès le démarrage de l'app | S | Phase 1 |
| Garder le modèle en mémoire entre les transcriptions (déjà le cas via le subprocess) | S | Phase 1 |
| Explorer le partage de mémoire MLX entre sessions (mmap des poids) | L | 3.3.1 |
| Mesurer le temps de warmup et optimiser (modèle plus petit pour le warmup ?) | M | 3.1 |

### 3.4 VAD (Voice Activity Detection)
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Intégrer Silero VAD ou un VAD simple basé sur l'énergie du signal | M | Phase 1 |
| Couper les silences en début/fin d'enregistrement avant transcription | M | 3.4.1 |
| Mesurer l'impact sur la latence de transcription | S | 3.4.2 |
| Option pour désactiver le VAD | S | 3.4.1 |

### 3.5 Streaming audio
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Explorer le passage de l'audio en streaming (pipe binaire) plutôt qu'en WAV fichier | L | Phase 1 |
| Protocole binaire : header avec sample rate, puis chunks PCM | L | 3.5.1 |
| Mesurer le gain de latence (suppression de l'écriture WAV) | S | 3.5.2 |

---

## Phase 4 — Migration voxtral.c _(exploré, mis en attente)_

> Objectif initial : remplacer le bridge Python par voxtral.c (C pur, Metal).
>
> **Résultat de l'exploration (mars 2026) :** voxtral.c compilé et intégré via SwiftPM avec
> succès, mais les performances sont insuffisantes pour un usage PTT quotidien. Le modèle
> BF16 (8.9 GB) sans quantification est ~5-10× plus lent que voxmlx avec le modèle 6-bit.
> voxtral.c ne supporte pas encore la quantification.
>
> **Décision :** revenir à Python/MLX et attaquer Phase 4B (mlx-audio-swift) dès que
> voxtral.c supporte les modèles quantifiés, ou en parallèle via mlx-audio-swift.

### 4.1 Évaluation voxtral.c ✅
| Tâche | Complexité | Statut |
|-------|:----------:|--------|
| Évaluer la maturité de voxtral.c (API, documentation, support Metal) | M | ✅ fait |
| Compiler voxtral.c sur macOS et valider l'inférence d'un fichier WAV | M | ✅ fait — 49 ms/step Metal sur M-series |
| Benchmark voxtral.c vs voxmlx (latence, qualité, mémoire) | L | ✅ fait — trop lent sans quantification |

### 4.2 Intégration Swift ↔ C _(partielle)_
| Tâche | Complexité | Statut |
|-------|:----------:|--------|
| Créer un `module.modulemap` + clangTarget SwiftPM | M | ✅ fait |
| Wrapper Swift `VoxtralEngine` autour des fonctions C | L | ✅ fait — mais mis en veille |
| Capture audio via `vox_mic_*` (AudioQueue) | L | ✅ fait |
| Intégrer le pipeline complet dans le process Swift | L | ✅ fait — perf insuffisante |

### 4.3 Suppression Python _(bloquée par les perfs)_
| Tâche | Complexité | Statut |
|-------|:----------:|--------|
| Supprimer le subprocess Python et le protocole stdin/stdout | S | ⏸ en attente de 4B |
| Supprimer `stt/transcribe.py` et `requirements.txt` | S | ⏸ en attente de 4B |
| Tester le pipeline complet sans Python | M | ⏸ en attente de 4B |

---

## Phase 4B — Migration mlx-audio-swift _(priorité suivante)_

> Objectif : éliminer Python en utilisant `mlx-audio-swift`, un package Swift natif qui
> fait tourner Voxtral via MLX directement dans le process Swift — sans subprocess, sans
> Python, avec les mêmes performances que voxmlx (modèle 6-bit quantifié, déjà téléchargé).

### Pourquoi mlx-audio-swift plutôt que voxtral.c

| Critère | voxtral.c | mlx-audio-swift |
|---------|-----------|-----------------|
| Modèle | BF16 8.9 GB (lent) | 6-bit quantifié 3.4 GB (rapide) ✅ |
| Backend | Metal + CPU BLAS | MLX optimisé Apple Silicon ✅ |
| Poids à télécharger | 8.9 GB | 0 (déjà présents) ✅ |
| Support Voxtral | ✅ | ✅ |
| Intégration SwiftPM | complexe (C/ObjC/Metal) | standard `.package(url:)` ✅ |
| Maturité | récent (fév. 2026) | actif, basé sur mlx-swift Apple |

### 4B.1 Validation standalone
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Prototype Swift CLI : charger Voxtral via mlx-audio-swift et transcrire un WAV | M | — |
| Valider les performances vs voxmlx (latence, qualité) | S | 4B.1.1 |
| Confirmer la compatibilité avec les poids existants (`mlx-community/Voxtral-Mini-4B-Realtime-6bit`) | S | 4B.1.1 |

### 4B.2 Intégration dans VoxtralPTT
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Ajouter `mlx-audio-swift` comme dépendance SwiftPM | S | 4B.1 |
| Implémenter `MLXEngine` remplaçant `STTBridge` (même protocole `STTBridgeDelegate`) | M | 4B.2.1 |
| Capture audio via `AVAudioEngine` (Swift natif, 16 kHz mono float32) | M | 4B.2.2 |
| Intégrer le pipeline complet : AVAudioEngine → MLX → paste | M | 4B.2.2, 4B.2.3 |

### 4B.3 Suppression Python
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Supprimer le subprocess Python et le protocole stdin/stdout | S | 4B.2 |
| Supprimer `stt/transcribe.py`, `requirements.txt`, `stt/` | S | 4B.3.1 |
| Mettre à jour README et documentation | S | 4B.3.2 |
| Tester le pipeline complet sans Python | M | 4B.3.1 |

---

## Phase 5 — Distribution

> Objectif : distribuer l'app proprement sur macOS.

### 5.1 Signing & Notarization
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Obtenir un certificat Developer ID (Apple Developer Program) | S | — |
| Configurer le code signing dans le build process | M | 5.1.1 |
| Appliquer les entitlements (audio-input, accessibility) au signing | S | 5.1.2 |
| Soumettre pour notarization via `notarytool` | M | 5.1.2 |
| Automatiser signing + notarization dans un script/Makefile | M | 5.1.3, 5.1.4 |

### 5.2 Installer
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Créer un .app bundle (Info.plist, icône, structure) | M | Phase 4 ou Phase 1 |
| Packager en DMG avec background image et lien vers /Applications | M | 5.2.1 |
| Alternative : packager en .pkg pour installation scriptée | M | 5.2.1 |
| Tester l'installation sur une machine vierge | M | 5.2.2 |

### 5.3 Auto-update
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Intégrer Sparkle framework pour les mises à jour automatiques | L | 5.2 |
| Héberger l'appcast XML (GitHub Releases ou S3) | M | 5.3.1 |
| Tester le flow de mise à jour (download, vérification signature, installation) | M | 5.3.2 |
| UI de mise à jour dans les préférences ("Check for updates") | S | 5.3.1 |

### 5.4 Démarrage au login
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Créer un LaunchAgent plist pour le démarrage automatique | S | 5.2 |
| Alternative : utiliser `SMLoginItemSetEnabled` (Service Management) | M | 5.2 |
| Toggle dans les préférences | S | 5.4.1 ou 5.4.2 |

### 5.5 Homebrew
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Créer un Homebrew Cask pour VoxtralPTT | M | 5.2 |
| Soumettre au tap homebrew-cask ou maintenir un tap perso | S | 5.5.1 |
| CI/CD pour publier automatiquement les nouvelles versions | L | 5.5.1 |

---

## Phase 6 — Port Arch Linux

> Objectif : porter VoxtralPTT sur Linux (Arch) avec un backend compatible.

### 6.1 Architecture Linux
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Choisir le stack : Tauri (Rust) + webview ou GTK natif | M | — |
| Évaluer les backends de transcription : vLLM, whisper.cpp, CTranslate2 | L | — |
| Définir le protocole de communication (réutiliser stdin/stdout ou gRPC) | M | 6.1.1 |

### 6.2 Application Tauri/Rust
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Scaffolding du projet Tauri | M | 6.1 |
| System tray avec icônes de statut | M | 6.2.1 |
| Global hotkey via `global-shortcut` de Tauri | M | 6.2.1 |
| Capture audio via ALSA/PulseAudio/PipeWire (cpal crate) | L | 6.2.1 |
| Subprocess bridge vers le backend de transcription | M | 6.2.4 |
| Paste via `xdotool` (X11) ou `wtype` (Wayland) | M | 6.2.1 |

### 6.3 Support Wayland / Hyprland
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Tester le global hotkey sous Wayland (limitations connues) | M | 6.2 |
| Implémenter le paste via `wl-copy` + `wtype` | M | 6.2 |
| Tester avec Hyprland, Sway, GNOME Wayland | L | 6.3.1, 6.3.2 |
| Fallback X11 via XWayland si nécessaire | M | 6.3.3 |

### 6.4 Backend transcription Linux
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Intégrer vLLM pour l'inférence GPU (NVIDIA CUDA) | L | 6.1.2 |
| Alternative CPU : whisper.cpp avec AVX2/AVX512 | L | 6.1.2 |
| Supporter le modèle Voxtral via les formats compatibles (GGUF, etc.) | M | 6.4.1 |

### 6.5 Packaging Linux
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Créer un PKGBUILD pour l'AUR | M | 6.2, 6.4 |
| Alternative : AppImage pour la portabilité | M | 6.2, 6.4 |
| Flatpak pour les distributions non-Arch | M | 6.2, 6.4 |
| CI/CD pour build automatique sur chaque release | L | 6.5.1 |

---

## Phase 7 — Features avancées

> Objectif : enrichir l'app avec des fonctionnalités différenciantes.

### 7.1 Multi-langue et auto-détection
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Passer le paramètre `language` au modèle Voxtral | S | Phase 1 |
| Mode auto-detect : laisser le modèle détecter la langue | S | 7.1.1 |
| UI pour sélectionner la langue dans les préférences | S | Phase 2 |
| Afficher la langue détectée dans l'overlay | S | 7.1.2, Phase 2 |

### 7.2 Historique des transcriptions
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Stocker les transcriptions dans une base SQLite locale | M | Phase 1 |
| UI de l'historique : liste scrollable avec timestamp, texte, durée | L | 7.2.1 |
| Recherche full-text dans l'historique | M | 7.2.1 |
| Export de l'historique (JSON, CSV, texte) | S | 7.2.1 |
| Option pour limiter la rétention (30 jours, 90 jours, illimité) | S | 7.2.1 |
| Copier une transcription passée dans le presse-papier | S | 7.2.2 |

### 7.3 Intégration Shortcuts.app
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Exposer une action Shortcuts "Transcrire audio" via App Intents | L | Phase 2 |
| Paramètres de l'action : langue, modèle, input audio | M | 7.3.1 |
| Retourner le texte transcrit comme résultat de l'action | S | 7.3.1 |

### 7.4 Correction post-transcription via LLM
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Intégrer un appel optionnel à un LLM (local ou API) pour corriger le texte | L | Phase 1 |
| Corrections : ponctuation, capitalisation, fautes de frappe | M | 7.4.1 |
| Reformatage : transformer le spoken text en texte écrit propre | M | 7.4.1 |
| Mode "commande" : interpréter des instructions vocales ("supprime le dernier mot") | XL | 7.4.1 |
| Option pour choisir le LLM de correction (local MLX ou API cloud) | M | 7.4.1 |
| Toggle pour activer/désactiver la correction | S | 7.4.1 |

### 7.5 Mode continu
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Mode alternatif : détection automatique de la parole (pas de push-to-talk) | XL | Phase 3 (VAD) |
| Utiliser le VAD pour détecter début/fin de parole automatiquement | L | 3.4, 7.5.1 |
| Transcrire et coller en continu tant que l'utilisateur parle | L | 7.5.2 |
| Timeout de silence configurable pour arrêter la transcription | S | 7.5.2 |
| Toggle push-to-talk vs continu dans les préférences | S | Phase 2, 7.5.1 |

### 7.6 Streaming transcription
| Tâche | Complexité | Dépendances |
|-------|:----------:|-------------|
| Explorer la transcription streaming (résultats intermédiaires pendant la parole) | XL | Phase 3 |
| Afficher les résultats partiels dans l'overlay en temps réel | L | 7.6.1, Phase 2 |
| Finaliser et coller le texte complet à la fin | M | 7.6.1 |

---

## Vue d'ensemble des dépendances entre phases

```
Phase 0 (PoC)
    └──> Phase 1 (Stabilisation)
             ├──> Phase 2 (UX)
             ├──> Phase 3 (Performance)
             │        └──> Phase 7 (Features avancées)
             ├──> Phase 4 (voxtral.c — exploré, en attente quantification)
             ├──> Phase 4B (mlx-audio-swift — priorité suivante)
             │        └──> Phase 5 (Distribution)
             └──> Phase 6 (Port Linux) [indépendant de Phase 4/4B]
```

## Priorités suggérées

1. **Court terme** : Phase 0 → Phase 1 (1-2 semaines)
2. **Moyen terme** : Phase 2 + Phase 3 en parallèle (2-4 semaines)
3. **Long terme** : Phase 4B → Phase 5, puis Phase 6 et Phase 7 selon les besoins
