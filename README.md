# VoxtralPTT

App macOS native (menu bar only) de **push-to-talk speech-to-text** utilisant [Voxtral Realtime 4B](https://huggingface.co/mlx-community/Voxtral-Mini-4B-Realtime-2602-4bit) via MLX pour la transcription 100% locale sur Apple Silicon.

**Maintiens Right ⌥ enfoncé → parle → relâche → le texte est collé dans le champ actif.**

---

## Architecture

```
┌─────────────────────────────────────────────┐
│                  macOS                       │
│                                              │
│  ┌──────────────────────┐                   │
│  │   VoxtralPTT (Swift) │                   │
│  │                      │                   │
│  │  ┌────────────────┐  │    stdin/stdout   │
│  │  │  Menu Bar Icon  │  │   ┌───────────┐  │
│  │  │  (SF Symbols)   │  │──▶│  Python    │  │
│  │  └────────────────┘  │   │  Bridge    │  │
│  │                      │◀──│           │  │
│  │  ┌────────────────┐  │   │  voxmlx   │  │
│  │  │  Global Hotkey  │  │   │  (MLX)    │  │
│  │  │  (Right ⌥)     │  │   └─────┬─────┘  │
│  │  └────────────────┘  │         │         │
│  │                      │         ▼         │
│  │  ┌────────────────┐  │   ┌───────────┐  │
│  │  │  CGEvent Paste  │  │   │  Metal    │  │
│  │  │  (Cmd+V)       │  │   │  GPU      │  │
│  │  └────────────────┘  │   └───────────┘  │
│  └──────────────────────┘                   │
└─────────────────────────────────────────────┘
```

### Flux de données

1. L'utilisateur maintient **Right ⌥** → Swift envoie `START` au subprocess Python
2. Python capture l'audio du micro via `sounddevice` (16 kHz, mono, PCM 16-bit)
3. L'utilisateur relâche **Right ⌥** → Swift envoie `STOP`
4. Python sauvegarde un WAV temporaire, transcrit via `voxmlx` (MLX/Metal)
5. Python renvoie `TEXT:<transcription>` à Swift
6. Swift colle le texte dans le champ actif via `CGEvent` (simulation Cmd+V)

### Protocole stdin/stdout

| Direction | Message | Description |
|-----------|---------|-------------|
| Swift → Python | `START` | Démarre l'enregistrement micro |
| Swift → Python | `STOP` | Arrête l'enregistrement, lance la transcription |
| Swift → Python | `QUIT` | Arrête le subprocess |
| Python → Swift | `READY` | Modèle chargé et prêt |
| Python → Swift | `REC` | Enregistrement démarré |
| Python → Swift | `TRANSCRIBING` | Transcription en cours |
| Python → Swift | `TEXT:<texte>` | Résultat de la transcription |
| Python → Swift | `ERROR:<msg>` | Message d'erreur |

---

## Prérequis

- **macOS 13+** (Ventura ou supérieur)
- **Apple Silicon** (M1/M2/M3/M4)
- **Swift 5.9+** (inclus avec Xcode 15+)
- **Python 3.11+**
- **~3 Go d'espace disque** pour le modèle (téléchargé automatiquement au premier lancement)

### Permissions requises

- **Microphone** : pour capturer l'audio
- **Accessibilité** : pour simuler Cmd+V et coller le texte

---

## Installation

### 1. Cloner le projet

```bash
git clone <url-du-repo> voxtral-ptt
cd voxtral-ptt
```

### 2. Setup Python (venv)

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r stt/requirements.txt
```

> Le modèle MLX sera téléchargé automatiquement au premier lancement (~3 Go).

### 3. Build Swift

```bash
swift build
```

L'exécutable est généré dans `.build/debug/VoxtralPTT`.

### 4. Lancer

```bash
# Avec le venv activé
swift run VoxtralPTT
```

Ou directement :

```bash
.build/debug/VoxtralPTT
```

> **Note :** Au premier lancement, le chargement du modèle peut prendre 30-60 secondes. L'icône menu bar affiche `⋯` pendant le chargement, puis `🎙` quand c'est prêt.

### 5. Accorder les permissions

1. **Microphone** : macOS demandera automatiquement l'accès au premier enregistrement
2. **Accessibilité** : Préférences Système → Confidentialité et sécurité → Accessibilité → ajouter VoxtralPTT (ou Terminal si lancé depuis le terminal)

---

## Utilisation

1. L'icône `🎙` apparaît dans la barre de menus
2. Placez le curseur dans n'importe quel champ de texte
3. **Maintenez Right ⌥** (Option droite) enfoncé
4. **Parlez**
5. **Relâchez Right ⌥**
6. Le texte transcrit est automatiquement collé dans le champ actif

### États de l'icône menu bar

| Icône | État |
|-------|------|
| `⋯` (ellipsis.circle) | Chargement du modèle |
| `🎙` (mic.circle) | Prêt |
| `🎙●` (mic.circle.fill) | Enregistrement en cours |
| `💬` (text.bubble) | Transcription en cours |

---

## Configuration

### Variables d'environnement

| Variable | Défaut | Description |
|----------|--------|-------------|
| `VOXTRAL_MODEL` | `mlx-community/Voxtral-Mini-4B-Realtime-2602-4bit` | Modèle MLX à utiliser |

Exemple avec un modèle différent :

```bash
VOXTRAL_MODEL=mlx-community/Voxtral-Mini-4B-Realtime-2602-bf16 swift run VoxtralPTT
```

---

## Structure du projet

```
voxtral-ptt/
├── Package.swift                  # Manifeste SwiftPM
├── README.md                      # Ce fichier
├── ROADMAP.md                     # Feuille de route détaillée
├── VoxtralPTT/
│   ├── main.swift                 # App Swift complète (menu bar, hotkey, bridge, paste)
│   └── VoxtralPTT.entitlements    # Permissions (micro, accessibility)
└── stt/
    ├── transcribe.py              # Bridge Python (capture audio, transcription MLX)
    └── requirements.txt           # Dépendances Python
```

---

## Dépannage

### "Permission denied" pour l'accessibilité

L'app a besoin de la permission Accessibility pour simuler Cmd+V. Si lancée depuis le Terminal, c'est **Terminal.app** (ou iTerm, etc.) qui doit avoir la permission Accessibility.

### Le modèle ne se charge pas

Vérifiez que le venv est activé et que `voxmlx` est installé :

```bash
source .venv/bin/activate
python3 -c "from voxmlx import transcribe; print('OK')"
```

### Pas de son capturé

Vérifiez que le micro fonctionne :

```bash
python3 -c "import sounddevice as sd; print(sd.query_devices())"
```

---

## Prochaines étapes

Consultez le [ROADMAP.md](ROADMAP.md) pour la feuille de route complète :

- **Phase 1** : Stabilisation (gestion d'erreurs, crash recovery, logging)
- **Phase 2** : UX (feedback sonore, overlay flottant, préférences)
- **Phase 3** : Performance (VAD, benchmark, optimisation quantization)
- **Phase 4** : Migration vers voxtral.c (suppression de la dépendance Python)
- **Phase 5** : Distribution (signing, notarization, DMG, Homebrew)
- **Phase 6** : Port Arch Linux (Tauri/Rust + vLLM)
- **Phase 7** : Features avancées (multi-langue, historique, mode continu, correction LLM)
