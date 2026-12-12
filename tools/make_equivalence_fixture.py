
import json
from pathlib import Path
from tools.sim.cards import load_cards
from tools.sim.combat_engine import CombatEngine

ROOT = Path(__file__).resolve().parents[1]
cards,_ = load_cards(ROOT/'game/data/cards/core_set.json')

def build_fixed_deck(cards, faction):
    pool = [c for c in cards if c.get('faction') == faction] + [c for c in cards if c.get('faction') == 'NEUTRAL']
    pool = sorted(pool, key=lambda c:(int(c.get('cost',0)), str(c.get('id',''))))
    deck=[]
    for card in pool:
        copies=sum(1 for d in deck if d.get('id')==card.get('id'))
        limit = 1 if str(card.get('rarity',''))=='legendary' else 2
        if copies < limit:
            deck.append(dict(card))
        if len(deck)==30: break
    for card in pool:
        while len(deck) < 30 and sum(1 for d in deck if d.get('id')==card.get('id')) < 3:
            deck.append(dict(card))
        if len(deck)>=30: break
    return deck[:30]

# scripted actions that are legal for this fixed setup; we simulate in python then store as fixture.
# We'll build actions by playing the obvious sequence.
cases=[]
specs=[
    ('UNE','XENOS', 777),
    ('NEXUS','UNE', 888),
]
for p0,p1,seed in specs:
    d0=build_fixed_deck(cards,p0); d1=build_fixed_deck(cards,p1)
    e=CombatEngine(); e.state.config['shuffle_decks']=False
    sr=e.setup_game(d0,d1,seed,0)
    assert sr.get('ok')
    actions=[]
    # play 40 steps scripted: always play first playable card (no target) else attack face else end turn
    for _ in range(60):
        if e.state.is_ended(): break
        p=e.state.current_player_index
        legal=e.get_legal_actions(p)
        chosen=None
        # prefer play card without target
        for a in legal:
            if a.get('type')=='play_card' and not a.get('requires_target'):
                chosen={'type':'play_card','hand_index':a['hand_index'],'target':{}}
                break
        if chosen is None:
            # play card needing target - pick commander enemy
            for a in legal:
                if a.get('type')=='play_card':
                    # determine target
                    hand=e.state.players[p].hand
                    idx=a['hand_index']
                    card=hand[idx] if 0<=idx<len(hand) else {}
                    target={}
                    for eff in card.get('effects',[]):
                        ts=str(eff.get('target',''))
                        if ts in ('enemy_unit_or_commander','enemy_commander'):
                            target={'type':'commander','player_index':1-p}
                        elif ts=='friendly_commander':
                            target={'type':'commander','player_index':p}
                        elif ts=='friendly_unit':
                            if e.state.players[p].board:
                                target={'type':'unit','player_index':p,'board_index':0}
                        elif ts=='friendly_unit_or_commander':
                            target={'type':'commander','player_index':p}
                    chosen={'type':'play_card','hand_index':a['hand_index'],'target':target}
                    break
        if chosen is None:
            # attack face
            for a in legal:
                if a.get('type')=='attack' and a.get('target',{}).get('type')=='commander':
                    chosen={'type':'attack','attacker_board_index':a['attacker_board_index'],'target':a['target']}
                    break
        if chosen is None:
            chosen={'type':'end_turn'}
        actions.append(chosen)
        if chosen['type']=='play_card':
            res=e.play_card(p, chosen['hand_index'], chosen.get('target',{}))
        elif chosen['type']=='attack':
            res=e.attack(p, chosen['attacker_board_index'], chosen['target'])
        else:
            res=e.end_turn(p)
        if not res.get('ok'):
            # fallback end turn
            actions[-1]={'type':'end_turn','fallback_from':chosen['type']}
            e.end_turn(p)
    cases.append({
        'name':f'{p0}_vs_{p1}_seed{seed}',
        'seed':seed,'p0_faction':p0,'p1_faction':p1,
        'shuffle_decks':False,
        'deck0_ids':[c['id'] for c in d0],'deck1_ids':[c['id'] for c in d1],
        'actions':actions,
        'expected':{'winner':e.state.winner_index,'turns':e.state.turn_number,'hp0':e.state.players[0].hp,'hp1':e.state.players[1].hp,'ended':e.state.is_ended(),'phase':e.state.phase}
    })
out = ROOT/'game/tests/fixtures/sim_equivalence.json'
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(json.dumps({'cases':cases}, ensure_ascii=False), encoding='utf-8')
print('wrote', out, 'cases', len(cases))
for c in cases: print(c['name'], c['expected'])
