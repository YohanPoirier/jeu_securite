# fonctions : paramètres, return, variables locales et globales, récursion
def carre(x):
    return x * x

def somme(n):
    s = 0
    for k in range(n + 1):
        s += k
    return s

def premier_pair(a, b):
    for k in range(a, b):
        if k % 2 == 0:
            return k
    return -1

def rien():
    pass

def fact(n):
    if n <= 1:
        return 1
    return n * fact(n - 1)

def fib(n):
    if n < 2:
        return n
    return fib(n - 1) + fib(n - 2)

taux = 3
def avec_global(x):
    return x * taux

def locale():
    taux = 10
    return taux

def affiche(a, b):
    print(a, b)

print(carre(7), somme(10), premier_pair(3, 9), premier_pair(5, 6))
print(rien())
print(fact(6), fib(12))
print(avec_global(5), locale(), taux)
affiche("x", carre(carre(2)))
k = 0
while k < 3:
    print(carre(k) + somme(k))
    k += 1
for i in range(3):
    for j in range(2):
        print(i, j, premier_pair(i, i + 3) + j)
def compte(n):
    while True:
        if n > 100:
            return n
        n = n * 2
print(compte(3))
