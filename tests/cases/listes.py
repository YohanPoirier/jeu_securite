# listes : création, append, len, indices, modification, parcours, partage
t = []
print(t, len(t))
for i in range(5):
    t.append(i * i)
print(t, len(t), t[0], t[4], t[-1], t[-2])
t[1] = 100
t[2] += 5
print(t)
s = 0
for x in t:
    s += x
print(s)
u = t
u.append(7)
print(t == u, len(t))
print([1, 2] == [1, 2], [1, 2] != [2, 1], [] == [])
taches = []
for i in range(7, 9):
    for j in range(12, 14):
        if (i + j) % 2 == 0:
            taches.append((i, j))
print(taches)
for p in taches:
    a, b = p
    print(a, b, p[0] + p[1])
for a, b in taches:
    print(a * b)
for n, in [(1,), (2,)]:
    print(n)
print(["a", 'b', True, None, (1, 2), [3]])
v = [3, 1, 2]
print(v.pop(), v, v.pop(0), v)
w = [1, 2] + [3]
print(w, (1, 2) + (3,))
def plus_grand(liste):
    m = liste[0]
    for x in liste:
        if x > m:
            m = x
    return m
print(plus_grand([4, 9, 2, 7]))
def doubles(liste):
    r = []
    for x in liste:
        r.append(2 * x)
    return r
print(doubles([1, 2, 3]))
k = 0
while k < len(t):
    if t[k] > 10:
        break
    k += 1
print(k)
if []:
    print("non")
if [0]:
    print("oui")
