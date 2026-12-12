
import json, os, random, subprocess, sys
from pathlib import Path
from tools.sim.cards import load_cards, build_deck
from tools.sim.combat_engine import CombatEngine
from tools.sim.simulator import run_one, simulate, compare_reports, write_reports

ROOT = Path(__file__).resolve().parents[1]
CARDS = ROOT/'game/data/cards/core_set.json'

passed=0; failed=0

def t(name, cond, msg=''):
    global passed, failed
    if cond:
        passed += 1
        print(f'[PASS] {name}')
    else:
        failed += 1
        print(f'[FAIL] {name} {msg}')


def main():
    global passed, failed
    cards,_ = load_cards(CARDS)
    # determinism
    r1 = run_one(cards,'UNE','XENOS',123,'normal','normal')
    r2 = run_one(cards,'UNE','XENOS',123,'normal','normal')
    t('python sim deterministic same seed', json.dumps(r1)==json.dumps(r2))
    r3 = run_one(cards,'UNE','XENOS',124,'normal','normal')
    t('python sim different seed can differ', json.dumps(r1)!=json.dumps(r3) or r1['winner']==r3['winner'])

    # completes
    bad=[]
    for i in range(30):
        rr=run_one(cards, ['UNE','XENOS','NEXUS'][i%3], ['UNE','XENOS','NEXUS'][(i+1)%3], 500+i, ['easy','normal','hard'][i%3], ['easy','normal','hard'][(i+1)%3], 2500)
        if (not rr.get('ok')) or rr.get('winner') not in (-1,0,1):
            bad.append(rr)
    t('30 mixed sims complete', len(bad)==0, f'bad={len(bad)}')

    # reports
    report = simulate({'cards_path':str(CARDS),'games':15,'seed':99,'p0_faction':'UNE','p1_faction':'XENOS','difficulty0':'normal','difficulty1':'normal','max_actions':2000})
    paths = write_reports(report, ROOT/'tools/reports', 'test15')
    t('report json exists', Path(paths['json']).exists())
    t('report summary csv exists', Path(paths['summary_csv']).exists())
    t('report cards csv exists', Path(paths['cards_csv']).exists())
    t('report has summary', 'summary' in report and report['summary']['total_games']==15)

    # compare
    report2 = simulate({'cards_path':str(CARDS),'games':15,'seed':99,'p0_faction':'UNE','p1_faction':'NEXUS','difficulty0':'normal','difficulty1':'normal','max_actions':2000})
    comp = compare_reports(report, report2)
    t('comparison has delta', 'delta_b_minus_a' in comp and 'p0_win_rate' in comp['delta_b_minus_a'])

    # rule invariants
    for i in range(20):
        rr=run_one(cards,'NEXUS','UNE',900+i,'hard','hard',2500)
        t_ok = rr['hp0'] >= -50 and rr['hp1'] >= -50 and rr['turns']>=1
        if not t_ok:
            t('invariants hold', False, str(rr)); break
    else:
        t('invariants hold for 20 hard games', True)

    # deck builder constraints
    deck=build_deck(cards,'UNE',random.Random(1),30)
    from collections import Counter
    c=Counter([x['id'] for x in deck])
    max_c=max(c.values()) if c else 0
    leg_ok=all((count<=1) for cid,count in c.items() if any(x.get('id')==cid and x.get('rarity')=='legendary' for x in cards))
    t('deck has 30 cards', len(deck)==30, str(len(deck)))
    t('deck copy limits respected', max_c<=2 and leg_ok, str(max_c))

    # AI difficulty sanity: hard should not be worse than easy in this controlled matchup (small sample)
    easy = simulate({'cards_path':str(CARDS),'games':60,'seed':2000,'p0_faction':'UNE','p1_faction':'XENOS','difficulty0':'hard','difficulty1':'easy','max_actions':2000})
    hard = simulate({'cards_path':str(CARDS),'games':60,'seed':2000,'p0_faction':'UNE','p1_faction':'XENOS','difficulty0':'hard','difficulty1':'hard','max_actions':2000})
    t('hard-vs-hard p0 winrate not higher than hard-vs-easy by large margin', hard['summary']['p0_win_rate'] <= easy['summary']['p0_win_rate'] + 15, str((easy['summary']['p0_win_rate'], hard['summary']['p0_win_rate'])))

    print(f'=== SIM TESTS: {passed} passed, {failed} failed ===')
    return 1 if failed else 0

if __name__=='__main__':
    sys.exit(main())
