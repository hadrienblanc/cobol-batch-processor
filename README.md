# COBOL Batch Banking Processor

Simulation d'un traitement batch bancaire nocturne en COBOL.

## Contexte metier

Une banque traite en masse un flux journalier de transactions via un batch nocturne. Le programme lit un fichier sequentiel de transactions a format fixe, applique credits et debits aux comptes, rejette les operations entrainant un solde negatif, et produit trois fichiers de sortie.

## Architecture technique

```
data/transactions.dat   -->  [BATCH PROCESSOR]  -->  output/balances.dat
                                                 -->  output/rejects.dat
                                                 -->  output/batch_report.txt
```

- **FILE SECTION** : gestion des 4 fichiers (entree + 3 sorties)
- **WORKING-STORAGE** : table de 10 000 comptes max via OCCURS, accumulateurs COMP-3
- **Tri** : bubble sort des comptes avant ecriture des soldes
- **Chronometrage** : mesure du temps d'execution via ACCEPT FROM TIME

## Format du fichier d'entree

`transactions.dat` - format fixe, 80 colonnes :

| Colonnes | Description              |
|----------|--------------------------|
| 1-6      | ID transaction (num)     |
| 7-14     | ID compte (alphanum)     |
| 15       | Type operation (+ ou -)  |
| 16-23    | Montant en centimes      |
| 24-31    | Date AAAAMMJJ            |
| 32-80    | Filler                   |

## Compilation et execution

Prerequis : GnuCOBOL (`brew install gnu-cobol`)

```bash
make          # compile et execute
make build    # compile uniquement
make run      # compile + execute
make clean    # nettoie les binaires et sorties
```

## Fichiers de sortie

- `output/balances.dat` : soldes finaux par compte (tries par ID)
- `output/rejects.dat` : transactions rejetees + code erreur (NEG/FMT)
- `output/batch_report.txt` : rapport d'execution avec compteurs et temps
