# tuples : renvois multiples, affectation multiple, affichage, comparaison
def divise(a, b):
    return a // b, a % b

def bornes(x, y):
    if x < y:
        return (x, y)
    return y, x

q, r = divise(17, 5)
print(q, r)
lo, hi = bornes(9, 4)
print(lo, hi)
t = divise(20, 6)
print(t)
print((1, "a", True, None))
print((3,), ())
a, b = 1, 2
a, b = b, a
print(a, b)
print((1, 2) == (1, 2), (1, 2) != (2, 1), (1, 2) == (1, 2, 3))
p = 4, 5
i, j = p
print(i + j, p)
if (0, 0):
    print("non vide")
if not ():
    print("vide")
def position():
    return 7, 13
for k in range(3):
    x, y = position()
    print(x + k, y - k)
