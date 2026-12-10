#!/usr/bin/env python3
"""Gera scripts/ui/screen_warmup.gd (rodar de noite-de-luta/ depois de criar tela ou class_name).

Na Godot 4.7, cada script que cita uma classe global (UIKit, FightKit, Matchmaker...) relê o
código dela ao compilar, se nenhum outro script em compilação a estiver segurando. Compilar as
39 telas uma a uma relia os mesmos kits dezenas de vezes (~7 s no servidor, bem mais no celular).
O script gerado declara um membro de cada classe global (o analisador resolve todas de uma vez e
as segura) e depois faz preload das telas, as mais usadas primeiro: tudo sai em ~2,5 s.
"""
import re

cache = open('.godot/global_script_class_cache.cfg', encoding='utf-8').read()
# Só as classes do jogo (o que está em tools/ não vai no APK).
names = [n for n, path in re.findall(r'"class": &"(\w+)",\s*"icon": "[^"]*",\s*"is_abstract": \w+,\s*"is_tool": \w+,\s*"language": &"\w+",\s*"path": "([^"]+)"', cache)
         if path.startswith('res://scripts/')]
src = open('scripts/autoload/ui_manager.gd', encoding='utf-8').read()
block = src.split('const SCREENS', 1)[1].split('\n}', 1)[0]
screens = re.findall(r'"(\w+)": "(res://[^"]+)"', block)
first = ['hub', 'org_hub', 'team', 'events', 'rankings', 'titles', 'org', 'market', 'gym', 'fighter',
         'hub_world', 'event', 'fight_plan', 'fight', 'inbox', 'offer', 'org_event', 'book']
order = [s for f in first for s in screens if s[0] == f] + [s for s in screens if s[0] not in first]
out = ['extends RefCounted',
       '## Gerado por tools/gen_screen_warmup.py (não editar à mão). Carregado em segundo plano por',
       '## UIManager.register_main: as classes globais primeiro (o analisador lê cada uma uma vez só)',
       '## e depois as telas, as mais usadas primeiro. Ver o comentário do gerador.',
       '']
pre = lambda k, p: 'const %s := preload("%s")' % ('S_' + k.upper(), p)
out += ['var _c%d: %s' % (i, n) for i, n in enumerate(names)]
out.append('')
out += [pre(k, p) for k, p in order]
open('scripts/ui/screen_warmup.gd', 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('%d classes, %d telas' % (len(names), len(order)))
