# Lab 12 — Bypass de détection root Android (Frida / Medusa)

**Module :** Sécurité des applications mobiles  
**Objectif :** Contourner les mécanismes de détection de root Android à l'aide de Frida (plan A) ou Medusa (plan B), et valider le bypass.

---

## Table des matières

1. [Prérequis](#1-prérequis)
2. [Installation et vérification](#2-installation-et-vérification)
3. [Déploiement de frida-server](#3-déploiement-de-frida-server)
4. [Scripts de bypass](#4-scripts-de-bypass)
   - [4.1 bypass_root.js (Java hooks)](#41-bypass_rootjs)
   - [4.2 bypass_native.js (Native hooks)](#42-bypass_nativejs)
5. [Exécution du bypass](#5-exécution-du-bypass)
6. [Validation](#6-validation)
7. [Dépannage](#7-dépannage)
8. [Livrables (captures d'écran)](#8-livrables)
9. [Conclusion](#9-conclusion)

---

## 1. Prérequis

Avant de commencer, assurez-vous de disposer de :

| Élément | Vérification |
|---------|-------------|
| Python 3.8+ | `python --version` |
| pip | `pip --version` |
| ADB (Android Platform Tools) | `adb version` |
| Appareil Android (8.0+) avec débogage USB activé | `adb devices` |
| Câble USB | — |
| Frida (côté PC) | `pip install frida frida-tools` |

### Installation rapide des dépendances

```powershell
# Windows (PowerShell)
pip install --upgrade frida frida-tools
```

```bash
# Linux / macOS
pip3 install --upgrade frida frida-tools
```

---

## 2. Installation et vérification

### 2.1 Vérifier Frida

```powershell
frida --version
python -c "import frida; print(frida.__version__)"
```

**Capture attendue :**  
![frida-version](screenshots/frida-version.png)  
*Les deux commandes doivent afficher la même version (ex: 16.5.9).*

### 2.2 Vérifier ADB et l'appareil

```powershell
adb version
adb devices
```

**Capture attendue :**  
![adb-devices](screenshots/adb-devices.png)  
*L'appareil doit apparaître avec le statut `device` (pas `unauthorized`).*

---

## 3. Déploiement de frida-server

### 3.1 Identifier l'architecture CPU

```powershell
adb shell getprop ro.product.cpu.abi
```

Exemple de sortie : `arm64-v8a` → architecture **arm64**.

### 3.2 Télécharger et pousser frida-server

1. Allez sur https://github.com/frida/frida/releases
2. Téléchargez `frida-server-<VERSION>-android-<ARCH>.xz`
3. Décompressez l'archive (7-Zip sur Windows, `xz -d` sur Linux/macOS)
4. Poussez le binaire sur l'appareil :

```powershell
adb push frida-server-16.5.9-android-arm64 /data/local/tmp/frida-server
adb shell chmod 755 /data/local/tmp/frida-server
```

### 3.3 Lancer frida-server

```powershell
adb shell "/data/local/tmp/frida-server -l 0.0.0.0 &"
```

**Alternative** (nouveau terminal) :
```powershell
adb shell
# puis dans le shell ADB :
/data/local/tmp/frida-server -l 0.0.0.0
```

### 3.4 Redirection de ports (si nécessaire)

```powershell
adb forward tcp:27042 tcp:27042
adb forward tcp:27043 tcp:27043
```

### 3.5 Vérifier la communication

```powershell
frida-ps -Uai
```

**Capture attendue :**  
![frida-ps](screenshots/frida-ps.png)  
*Vous devez voir la liste des applications installées (au moins 3 apps).*

---

## 4. Scripts de bypass

### 4.1 bypass_root.js

Fichier : `bypass_root.js`

Ce script hooke les mécanismes Java courants de détection de root :

| Mécanisme | Méthode hookée | Action |
|-----------|----------------|--------|
| `android.os.Build.TAGS` | `Object.defineProperty` | Retourne `"release-keys"` |
| `com.scottyab.rootbeer.RootBeer` | `isRooted()`, `isRootedWithBusyBoxCheck()` | Retourne `false` |
| `java.io.File.exists()` | Vérifie `suspiciousPaths` | Retourne `false` pour les chemins root |
| `java.lang.Runtime.exec()` | Toutes les surcharges | Remplace `su`/`busybox` par `echo` |

### 4.2 bypass_native.js

Fichier : `bypass_native.js`

Ce script hooke les appels système natifs C/C++ :

| Fonction | Description |
|----------|-------------|
| `open()` | Interception d'ouverture de fichiers suspects |
| `openat()` | Variante avec répertoire |
| `access()` | Test d'accès aux fichiers |
| `stat()` / `lstat()` | Informations sur les fichiers |

---

## 5. Exécution du bypass

### 5.1 Avec les deux scripts combinés

```powershell
frida -U -f com.example.rootcheck -l bypass_root.js -l bypass_native.js --no-pause
```

> **Remarque :** Remplacez `com.example.rootcheck` par le package de l'application cible.

### 5.2 Avec un seul script (Java uniquement)

```powershell
frida -U -f com.example.rootcheck -l bypass_root.js --no-pause
```

### 5.3 Attacher à un processus déjà lancé

Si l'application plante au lancement :

```powershell
# 1. Lancez l'application manuellement
# 2. Trouvez le PID
frida-ps -Uai | findstr "rootcheck"
# 3. Attachez-vous
frida -U --attach <PID> -l bypass_root.js
```

**Capture attendue (logs console) :**  
![frida-logs](screenshots/frida-logs.png)  
*Vous devez voir les `[+]` confirmant que les hooks sont installés.*

---

## 6. Validation

### Avant le bypass

L'application affiche un message de type :
- "Root detected"
- "Votre appareil est rooté"
- Blocage de l'accès

### Après le bypass

L'application affiche :
- "Not rooted" / "Device is secure"
- Les fonctionnalités précédemment bloquées sont accessibles

**Captures avant/après :**  
![before](screenshots/before-bypass.png)  →  ![after](screenshots/after-bypass.png)

---

## 7. Dépannage

| Problème | Solution |
|----------|----------|
| `adb devices` liste `unauthorized` | Débranchez/rebranchez l'USB, acceptez la demande sur le téléphone |
| `frida-ps -Uai` échoue | Vérifiez que frida-server tourne (`adb shell ps \| grep frida`) |
| L'application plante au lancement | Utilisez `--attach` au lieu de `--spawn` |
| Incompatibilité de versions | `pip install -U frida frida-tools` et utilisez la **même version** de frida-server |
| L'application détecte Frida | Utilisez un script anti-Frida (masquage de ports, strings) |

---

## 8. Livrables

Pour valider le lab, vous devez fournir les captures d'écran suivantes :

| # | Capture | Contenu attendu |
|---|---------|----------------|
| 1 | `screenshots/frida-version.png` | `frida --version` + `python -c "import frida; print(frida.__version__)"` |
| 2 | `screenshots/adb-devices.png` | `adb devices` listant l'appareil |
| 3 | `screenshots/frida-ps.png` | `frida-ps -Uai` listant au moins 3 applications |
| 4 | `screenshots/frida-logs.png` | Console Frida montrant les hooks `[+]` |
| 5 | `screenshots/before-bypass.png` | Application avant : "Root detected" |
| 6 | `screenshots/after-bypass.png` | Application après : "Not rooted" |

### Structure des fichiers attendue

```
laab12/
├── README.md
├── bypass_root.js
├── bypass_native.js
├── screenshots/
│   ├── frida-version.png
│   ├── adb-devices.png
│   ├── frida-ps.png
│   ├── frida-logs.png
│   ├── before-bypass.png
│   └── after-bypass.png
└── (autres fichiers de preuve)
```

---

## 9. Conclusion

Ce laboratoire a démontré le contournement des mécanismes de détection de root Android à l'aide de **Frida**, un framework d'instrumentation dynamique.

### Résumé des techniques utilisées

1. **Hooks Java** : interception de `Build.TAGS`, `File.exists()`, `Runtime.exec()`, et `RootBeer.isRooted()` pour mentir à l'application sur l'état du root.
2. **Hooks natifs** : blocage des appels système `open()`, `access()`, `stat()` sur les fichiers suspects (`/system/bin/su`, `/sbin/su`, etc.).
3. **Déploiement** : frida-server côté appareil + scripts Frida côté PC, communiquant via ADB.

### Alternatives (Medusa)

Si vous préférez utiliser **Medusa** (une surcouche qui automatise Frida), le principe reste le même :

```powershell
# Exemple avec Medusa
git clone <URL_MEDUSA>
cd Medusa
pip install -r requirements.txt
python medusa.py --usb --spawn com.example.rootcheck --module root-bypass
```

Medusa fournit des modules prêts à l'emploi (`root-bypass`, `ssl-bypass`, etc.) mais repose sur la même infrastructure Frida.

### Usage éthique

> **Important :** Ces techniques sont destinées uniquement à des fins éducatives et de test de sécurité sur des applications que vous êtes autorisé à analyser. L'utilisation de ces méthodes pour contourner des protections sans autorisation est illégale.

---

*Réalisé dans le cadre du module "Sécurité des applications mobiles" — 2026*
