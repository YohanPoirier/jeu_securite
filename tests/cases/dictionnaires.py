# dictionnaires, « in », chaînes : ce qu'il faut pour la caisse
tarifs = {"Lait": 3, "Pain": 2, "Farine": 4, "Fraises": 6}
print(tarifs, len(tarifs))
print(tarifs["Pain"], "Lait" in tarifs, "Ballon" in tarifs, "Ballon" not in tarifs)
tarifs["Riz"] = 5
tarifs["Lait"] += 1
print(tarifs)
total = 0
for p in ["Lait", "Ballon", "Farine", "Riz"]:
    if p in tarifs:
        total += tarifs[p]
print(total)
for cle in tarifs:
    print(cle, tarifs[cle])
print(tarifs.get("Ballon"), tarifs.get("Ballon", 0), tarifs.get("Riz", 0))
print("Riz" in tarifs.keys(), 5 in tarifs.values())
d = {}
d[(1, 2)] = "a"
print(d, (1, 2) in d, {} == {}, {"a": 1} == {"a": 1})
mot = "Fraises"
print(mot[0], mot[-1], len(mot), mot[0] == "F", mot.startswith("Fr"), mot.endswith("s"))
print(mot.upper(), mot.lower(), "ai" in mot, "z" in mot)
lettres = []
for c in "abc":
    lettres.append(c)
print(lettres, 3 in [1, 2, 3], 4 in (1, 2), 1 not in [2])
prix = [5, 2, 8, 2]
m = prix[0]
for x in prix:
    if x < m:
        m = x
print(m, min(5, 2), total - m // 2)
compte = {}
for p in ["a", "b", "a"]:
    if p in compte:
        compte[p] += 1
    else:
        compte[p] = 1
print(compte)
