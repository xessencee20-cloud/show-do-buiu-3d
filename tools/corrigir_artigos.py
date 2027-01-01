#!/usr/bin/env python3
"""Corrige artigos nas perguntas geradas por modelo ("capital de Bolívia" -> "capital da Bolívia")."""
import json, re
P = 'assets/data/questions.json'
raw = open(P, encoding='utf-8').read()
q = json.loads(raw)
none = set('Angola Cuba Israel Portugal Moçambique Gana Marrocos Alagoas Goiás Pernambuco Sergipe Rondônia Roraima'.split()) | {'Costa Rica', 'Mato Grosso', 'Mato Grosso do Sul', 'Minas Gerais', 'Santa Catarina', 'São Paulo'}
pl_m = {'Estados Unidos', 'Países Baixos (Holanda)', 'Países Baixos'}
pl_f = {'Filipinas'}
masc = set('Canadá Catar Chile Egito Equador Irã Japão México Panamá Paraguai Peru Quênia Senegal Uruguai Vietnã Líbano Iraque Nepal Brasil Acre Amapá Amazonas Ceará Maranhão Paraná Pará Piauí Tocantins'.split()) | {'Reino Unido', 'Espírito Santo', 'Rio Grande do Norte', 'Rio Grande do Sul', 'Rio de Janeiro', 'Distrito Federal'}
fem = set('Alemanha Argentina Austrália Bolívia Bélgica China Colômbia Croácia Dinamarca Espanha Etiópia Finlândia França Grécia Hungria Indonésia Irlanda Islândia Itália Jamaica Nigéria Noruega Polônia Romênia Rússia Suécia Suíça Tailândia Tunísia Turquia Ucrânia Venezuela Áustria Índia Bahia Paraíba Ásia Europa África Oceania América Mongólia Inglaterra'.split()) | {'Arábia Saudita', 'Coreia do Sul', 'Nova Zelândia', 'República Tcheca', 'África do Sul', 'América do Sul', 'América do Norte', 'América Central'}


def art(n):
    return '' if n in none else 'os' if n in pl_m else 'as' if n in pl_f else 'o' if n in masc else 'a' if n in fem else None


def pre(p, n):
    a = art(n)
    return None if a is None else ({'de': 'd', 'em': 'n'}[p] + a + ' ' + n if a else p + ' ' + n)


n_fix = 0
for x in q:
    old = (x['question'], x['explanation'])
    t = x['question']
    m = re.match(r'Em qual região ou continente está localizado (.+)\?$', t)
    if m and art(m[1]) is not None:
        a = art(m[1])
        x['question'] = 'Em qual região ou continente %s %s?' % ('ficam' if a in ('os', 'as') else 'fica', (a + ' ' if a else '') + m[1])
    m = re.match(r'(Qual é a capital )de (.+)\?$', t)
    if m and pre('de', m[2]):
        x['question'] = m[1] + pre('de', m[2]) + '?'
    m = re.match(r'Qual é a capital do estado de (.+)\?$', t)
    if m and pre('de', m[1]):
        x['question'] = 'Qual é a capital do estado ' + pre('de', m[1]) + '?'
    e = x['explanation']
    m = re.match(r'(.+) fica em (.+)\.$', e)
    if m and pre('em', m[2]):
        s, a = m[1], art(m[1]) if t.startswith('Em qual região') else None
        if a:
            s = a.capitalize() + ' ' + s
        x['explanation'] = s + (' ficam ' if a in ('os', 'as') else ' fica ') + pre('em', m[2]) + '.'
    m = re.match(r'(.+ do estado )de (.+)\.$', e)
    if m and pre('de', m[2]):
        x['explanation'] = m[1] + pre('de', m[2]) + '.'
    m = re.match(r'A capital de (.+) é (.+)\.$', e)
    if m and pre('de', m[1]):
        x['explanation'] = 'A capital %s é %s.' % (pre('de', m[1]), m[2])
    m = re.match(r'(.+ é a capital )de (.+?)( \(.+)$', e)
    if m and pre('de', m[2]):
        x['explanation'] = m[1] + pre('de', m[2]) + m[3]
    n_fix += old != (x['question'], x['explanation'])
indent = 2 if raw[:5].count('\n') else None
open(P, 'w', encoding='utf-8').write(json.dumps(q, ensure_ascii=False, indent=indent))
print('corrigidas', n_fix, 'de', len(q))
