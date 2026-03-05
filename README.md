# burn-CDs-tools
### Objectif

Graver un **CD audio lisible en voiture** avec `wodim` sous Linux (Kali/Ubuntu) en corrigeant l’erreur :

```
bad audio track size
```

Cause : une piste n’a pas une longueur multiple de **588 samples** (taille d’un secteur CDDA).

---

# 1. Rappel des contraintes CD audio

Format obligatoire :

* **44100 Hz**
* **16-bit**
* **stéréo**
* **samples % 588 = 0**

---

# 2. Debug : identifier les pistes problématiques

Lister les informations :

```bash
soxi *.wav
```

ou plus lisible :

```bash
for f in *.wav; do
  echo "$f"
  soxi "$f" | grep "CDDA sectors"
done
```

Si une ligne contient :

```
CDDA sectors = XXXX.X
```

→ la piste **n’est pas alignée**.

Exemple :

```
7933206 samples = 13491.8 CDDA sectors
```

---

# 3. Calcul du padding

### Étape 1 — calculer le reste

```
reste = samples % 588
```

exemple :

```
7933206 % 588 = 498
```

### Étape 2 — calculer le padding

```
padding = 588 - reste
```

exemple :

```
588 - 498 = 90
```

### Vérification

```
7933206 + 90 = 7933296
7933296 / 588 = 13492 (entier)
```

---

# 4. Script Bash pour calculer le padding

```bash
for f in *.wav; do
  samples=$(soxi -s "$f")
  r=$(( samples % 588 ))
  pad=$(( (588 - r) % 588 ))
  echo "$f : samples=$samples reste=$r padding=$pad"
done
```

---

# 5. Conversion format CD (si nécessaire)

Si un fichier n’est pas en **44100 / 16-bit / stéréo** :

```bash
sox input.wav -r 44100 -b 16 -c 2 output.wav
```

---

# 6. Correction du padding (méthode simple)

Convertir le padding en secondes :

```
seconds = padding / 44100
```

exemple :

```
90 / 44100 ≈ 0.002040816 s
```

Puis :

```bash
sox "08-30-girlfriends-(yeah-yeah).wav" fixed.wav pad 0 0.002040816
```

Vérifier :

```bash
soxi fixed.wav
```

La ligne doit afficher :

```
CDDA sectors = XXXX
```

sans décimales.

---

# 7. Script Bash automatique (conversion + padding)

```bash
mkdir -p cd_ready

for f in *.wav; do
  samples=$(soxi -s "$f")
  r=$(( samples % 588 ))
  pad=$(( (588 - r) % 588 ))

  seconds=$(awk -v p="$pad" 'BEGIN { printf "%.10f", p/44100 }')

  sox "$f" -r 44100 -b 16 -c 2 "cd_ready/$f" pad 0 "$seconds"
done
```

---

# 8. Vérification finale

```bash
for f in cd_ready/*.wav; do
  echo "$f"
  soxi "$f" | grep "CDDA sectors"
done
```

Toutes les valeurs doivent être **entières**.

---

# 9. Gravure du CD audio

```bash
cd cd_ready
sudo wodim dev=/dev/sr0 speed=8 -dao -audio *.wav
```

Options :

| option    | rôle                                           |
| --------- | ---------------------------------------------- |
| `-audio`  | format CD audio                                |
| `-dao`    | Disc-At-Once (meilleure compatibilité voiture) |
| `speed=8` | gravure stable                                 |

---

# 10. Bonnes pratiques

* utiliser **CD-R** (pas CD-RW)
* vitesse **4x ou 8x**
* numéroter les pistes :

```
01-track.wav
02-track.wav
03-track.wav
```

L’ordre de gravure = ordre alphabétique.

---

# Résumé rapide

1. vérifier

```bash
soxi *.wav
```

2. calculer

```
padding = 588 - (samples % 588)
```

3. corriger

```bash
sox input.wav output.wav pad 0 padding/44100
```

4. graver

```bash
sudo wodim dev=/dev/sr0 -dao -audio *.wav
```
