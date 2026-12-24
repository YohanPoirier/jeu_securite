t = [5, 2, 8, 1]
j = 0
t[j], t[j + 1] = t[j + 1], t[j]
print(t)
a, t[3] = 7, 9
print(t, a)
i = 0
i, t[i] = 2, 100
print(i, t)
for k in range(len(t) - 1):
    if t[k] > t[k + 1]:
        t[k], t[k + 1] = t[k + 1], t[k]
print(t)
