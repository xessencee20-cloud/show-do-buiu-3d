#!/usr/bin/env python3
"""Junta escritas.txt e tabelas.txt ao banco do jogo, sem repetir o que ele já tem.
Uso: python3 tools/perguntas/juntar.py   (pode rodar de novo: só entra o que falta)"""
import json, random, re, unicodedata, collections
from pathlib import Path
AQUI = Path(__file__).parent
BANCO = AQUI.parent.parent / 'assets/data/questions.json'
NIVEL = {'F': 'Fácil', 'M': 'Média', 'D': 'Difícil', 'X': 'Milhão'}

def norm(t):
    t = unicodedata.normalize('NFD', t.lower())
    return ' '.join(re.sub(r'[^a-z0-9 ]', ' ', ''.join(c for c in t if unicodedata.category(c) != 'Mn')).split())

VAZIAS = set('a o as os um uma de da do das dos e em no na nos nas que qual quais quem com por para se ao foi e fica ficam pais estado capital cidade'.split())
def chave(t):
    return ' '.join(p for p in norm(t).split() if p not in VAZIAS)

banco = json.loads(BANCO.read_text())
vistas = {norm(q['question']) for q in banco}
# (categoria, resposta) -> perguntas: serve para achar o mesmo fato escrito de outro jeito
fatos = collections.defaultdict(list)
for q in banco:
    fatos[norm(q['options'][q['answer']])].append(chave(q['question']))
    # fato ao contrário: "X é a capital de qual país?" cobre "Qual é a capital de Y?"
novas, puladas = [], 0

def repete(perg, certa, ancora):
    if norm(perg) in vistas:
        return True
    a = chave(ancora)
    return bool(a) and any(f' {a} ' in f' {t} ' for t in fatos[norm(certa)])

def por(cat, niv, perg, certa, erradas, exp, ancora):
    global puladas
    perg, certa = perg.strip(), certa.strip()
    erradas = [e.strip() for e in erradas]
    ops = [certa] + erradas
    assert len({norm(o) for o in ops}) == 4 or len({o.lower() for o in ops}) == 4, (perg, ops)
    assert niv in NIVEL and exp.strip(), perg
    if repete(perg, certa, ancora):
        puladas += 1
        return
    r = random.Random(norm(perg))
    r.shuffle(ops)
    vistas.add(norm(perg))
    novas.append({'category': cat, 'difficulty': NIVEL[niv], 'question': perg, 'options': ops, 'answer': ops.index(certa), 'explanation': exp.strip()})

cats = {q['category'] for q in banco}
for l in (AQUI / 'escritas.txt').read_text().splitlines():
    if not l or l[0] == '#':
        continue
    p = l.split('|')
    assert len(p) == 8 and p[0] in cats, l
    por(p[0], p[1], p[2], p[3], p[4:7], p[7], p[2])

NO = set('Japão México Equador Canadá Peru Chile Brasil Marrocos Egito Vietnã Sudão Camboja Uruguai Catar Paraná Ceará Pará Piauí Maranhão Acre Amazonas Tocantins'.split()) | {'Espírito Santo', 'Rio Grande do Sul', 'Rio Grande do Norte', 'Rio de Janeiro', 'sul da África'}
EM = {'Minas Gerais', 'Santa Catarina', 'Pernambuco', 'Goiás', 'Alagoas', 'Rondônia', 'Mato Grosso', 'Mato Grosso do Sul', 'Sergipe', 'São Paulo', 'Portugal', 'Madagascar'}
def em(x, de=False):
    a = 'o' if x in NO else '' if x in EM else 'os' if x in ('Estados Unidos', 'Emirados Árabes Unidos', 'Andes') else 'as' if x == 'Ilhas Galápagos' else 'a'
    return (('d' + a if a else 'de') if de else ('n' + a if a else 'em')) + ' ' + x

maiuscula = lambda t: t[0].upper() + t[1:]
cab = None
for l in (AQUI / 'tabelas.txt').read_text().splitlines():
    if l.startswith('@'):
        cab = [x.strip() for x in l[1:].split('|')]
        assert cab[0] in cats, l
        continue
    pares = [x.rsplit('=', 1) for x in l.split(';') if x.strip()]
    pares = [(a.strip(), b.strip()) for a, b in pares]
    todas = list(dict.fromkeys(b for _, b in pares))
    for a, b in pares:
        r = random.Random(a + b)
        outras = [x for x in todas if x != b]
        if b.isdigit():
            outras = sorted(outras, key=lambda x: abs(int(x) - int(b)))[:5]
        err = r.sample(outras, 3)
        cap = lambda o: maiuscula(o) if len(o) > 2 else o
        por(cab[0], cab[1], maiuscula(cab[2].replace('{1}', a)), cap(b), [cap(x) for x in err], maiuscula(cab[3].replace('{1}', a).replace('{2}', b).replace('{em2}', em(b)).replace('{de2}', em(b, True))).replace('..', '.'), re.sub(r'^(d[aeo]s?|o|a|os|as|em|n[ao]) ', '', a))

prox = max(q['id'] for q in banco) + 1
for k, q in enumerate(novas):
    banco.append({'id': prox + k, **q})
BANCO.write_text('[\n' + ',\n'.join(json.dumps(q, ensure_ascii=False) for q in banco) + '\n]\n')
print(f'{len(novas)} novas, {puladas} já existiam, total {len(banco)}')
c = collections.Counter(q['difficulty'] for q in banco)
print(dict(c))
