import argparse, csv, json, os, random, statistics
from pathlib import Path
from .cards import load_cards, build_deck
from .combat_engine import CombatEngine
from .ai import choose_action

def run_one(cards, p0_faction, p1_faction, seed, difficulty0='normal', difficulty1='normal', max_actions=2000, deck0=None, deck1=None, record_trace=False):
    rng0=random.Random(seed*101+1)
    rng1=random.Random(seed*101+2)
    d0 = deck0 if deck0 is not None else build_deck(cards, p0_faction, rng0)
    d1 = deck1 if deck1 is not None else build_deck(cards, p1_faction, rng1)
    engine = CombatEngine()
    sr = engine.setup_game(d0,d1, seed, 0)
    if not sr.get('ok'):
        return {'ok':False,'reason':sr.get('reason','setup_failed'),'seed':seed}
    actions=0
    cards_played={0:{},1:{}}
    damage_to_commander={0:0,1:0}
    trace=[]
    while not engine.state.is_ended() and actions < max_actions:
        p = engine.state.current_player_index
        diff = difficulty0 if p==0 else difficulty1
        action = choose_action(engine, p, diff)
        atype = str(action.get('type','end_turn'))
        if record_trace:
            trace.append({'p':p,'action':action})
        if atype=='play_card':
            idx=int(action.get('hand_index',-1))
            card_id = ''
            if 0 <= idx < len(engine.state.players[p].hand):
                card_id = str(engine.state.players[p].hand[idx].get('id',''))
            res = engine.play_card(p, idx, action.get('target',{}))
            if res.get('ok') and card_id:
                cards_played[p][card_id]=cards_played[p].get(card_id,0)+1
        elif atype=='attack':
            atk_idx=int(action.get('attacker_board_index',-1))
            target=action.get('target',{})
            atk=0
            if 0 <= atk_idx < len(engine.state.players[p].board):
                atk=int(engine.state.players[p].board[atk_idx].get('attack',0))
            res = engine.attack(p, atk_idx, target)
            if res.get('ok') and str(target.get('type'))=='commander':
                tid=int(target.get('player_index',1-p))
                damage_to_commander[tid]=damage_to_commander.get(tid,0)+atk
        else:
            res = engine.end_turn(p)
        actions += 1
        if not res.get('ok'):
            res2 = engine.end_turn(p)
            actions += 1
            if record_trace:
                trace.append({'p':p,'action':{'type':'end_turn','fallback':True,'reason':res.get('reason')}})
            if not res2.get('ok'):
                engine.state.phase='ended'
                engine.state.winner_index=1-p
                engine.state.log_event('forced_end',{'reason':'stuck','last_reason':res.get('reason')})
                break
    if not engine.state.is_ended():
        hp0=engine.state.players[0].hp; hp1=engine.state.players[1].hp
        if hp0==hp1: winner=-1
        elif hp0>hp1: winner=0
        else: winner=1
        engine.state.phase='ended'; engine.state.winner_index=winner
    out = {
        'ok':True,
        'seed':seed,
        'winner':engine.state.winner_index,
        'turns':engine.state.turn_number,
        'actions':actions,
        'hp0':engine.state.players[0].hp,
        'hp1':engine.state.players[1].hp,
        'p0_faction':p0_faction,'p1_faction':p1_faction,
        'd0':difficulty0,'d1':difficulty1,
        'cards_played_p0':cards_played[0],
        'cards_played_p1':cards_played[1],
        'damage_to_p0':damage_to_commander.get(0,0),
        'damage_to_p1':damage_to_commander.get(1,0),
        'deck0_ids':[c['id'] for c in d0],
        'deck1_ids':[c['id'] for c in d1],
    }
    if record_trace:
        out['trace']=trace
        out['deck0']=d0
        out['deck1']=d1
    return out

def aggregate(results):
    total=len(results)
    wins0=sum(1 for r in results if r.get('winner')==0)
    wins1=sum(1 for r in results if r.get('winner')==1)
    draws=sum(1 for r in results if r.get('winner')==-1)
    turns=[r['turns'] for r in results if r.get('ok')]
    avg_turns=statistics.mean(turns) if turns else 0
    p90_turns=statistics.quantiles(turns, n=10)[8] if len(turns) >= 10 else (max(turns) if turns else 0)
    # card usage
    usage={}; played_games={}; played_wins={}
    deck_appearances={}; deck_wins={}
    faction_stats={}
    for r in results:
        # faction matchup stats
        fk = f"{r.get('p0_faction','?')}vs{r.get('p1_faction','?')}"
        faction_stats.setdefault(fk, {'games':0,'p0_wins':0,'p1_wins':0,'draws':0,'turns':[]})
        faction_stats[fk]['games']+=1
        faction_stats[fk]['turns'].append(r.get('turns',0))
        if r.get('winner')==0: faction_stats[fk]['p0_wins']+=1
        elif r.get('winner')==1: faction_stats[fk]['p1_wins']+=1
        else: faction_stats[fk]['draws']+=1
        for side_key, won, deck_key in [('cards_played_p0', r.get('winner')==0, 'deck0_ids'), ('cards_played_p1', r.get('winner')==1, 'deck1_ids')]:
            # per-game played presence
            seen_played=set()
            for cid,count in r.get(side_key,{}).items():
                usage[cid]=usage.get(cid,0)+count
                seen_played.add(cid)
            for cid in seen_played:
                played_games[cid]=played_games.get(cid,0)+1
                if won: played_wins[cid]=played_wins.get(cid,0)+1
            seen=set()
            for cid in r.get(deck_key,[]):
                if cid in seen: continue
                seen.add(cid)
                deck_appearances[cid]=deck_appearances.get(cid,0)+1
                if won: deck_wins[cid]=deck_wins.get(cid,0)+1
    card_stats=[]
    for cid, games in deck_appearances.items():
        dw=deck_wins.get(cid,0)
        pg=played_games.get(cid,0)
        pw=played_wins.get(cid,0)
        deck_wr=(dw/games*100.0) if games else 0.0
        played_wr=(pw/pg*100.0) if pg else 0.0
        card_stats.append({'card_id':cid,'deck_appearances':games,'deck_wins':dw,'deck_win_rate':round(deck_wr,2),
                           'games_played':pg,'wins_when_played':pw,'played_win_rate':round(played_wr,2),'times_played':usage.get(cid,0)})
    card_stats.sort(key=lambda x:(-x['played_win_rate'],-x['times_played']))
    # outliers: use played_win_rate but require minimum played games and compare to global average
    eligible=[c for c in card_stats if c['games_played'] >= max(10, total*0.05)]
    over=[]; under=[]
    if eligible:
        mean_wr=statistics.mean([c['played_win_rate'] for c in eligible])
        for c in eligible:
            delta = c['played_win_rate'] - mean_wr
            c['delta_vs_mean_played_wr'] = round(delta,2)
            if delta >= 8: over.append(dict(c))
            if delta <= -8: under.append(dict(c))
        over.sort(key=lambda x:-x['delta_vs_mean_played_wr'])
        under.sort(key=lambda x:x['delta_vs_mean_played_wr'])
    matchup_summary={}
    for fk, fs in faction_stats.items():
        g=fs['games']
        matchup_summary[fk]={'games':g,'p0_wins':fs['p0_wins'],'p1_wins':fs['p1_wins'],'draws':fs['draws'],
                             'p0_win_rate':round(fs['p0_wins']/g*100,2) if g else 0,
                             'avg_turns':round(statistics.mean(fs['turns']),2) if fs['turns'] else 0}
    return {
        'total_games':total,
        'p0_wins':wins0,'p1_wins':wins1,'draws':draws,
        'p0_win_rate':round(wins0/total*100,2) if total else 0,
        'p1_win_rate':round(wins1/total*100,2) if total else 0,
        'draw_rate':round(draws/total*100,2) if total else 0,
        'avg_turns':round(avg_turns,2),
        'p90_turns':round(p90_turns,2),
        'max_turns':max(turns) if turns else 0,
        'min_turns':min(turns) if turns else 0,
        'matchups':matchup_summary,
        'overperforming_cards':over[:10],
        'underperforming_cards':under[:10],
        'card_stats':card_stats,
    }

def _load_deck_file(path, cards_by_id):
    data = json.loads(Path(path).read_text(encoding='utf-8'))
    if isinstance(data, dict) and 'ids' in data:
        ids = data['ids']
    elif isinstance(data, list):
        ids = data
    else:
        raise ValueError('Deck file must be a JSON list of card ids or {"ids":[...]}')
    deck=[]
    for cid in ids:
        if cid not in cards_by_id:
            raise ValueError(f'Unknown card id in deck: {cid}')
        deck.append(dict(cards_by_id[cid]))
    return deck

def simulate(config):
    cards_path=config.get('cards_path')
    cards,cards_by_id=load_cards(cards_path)
    n=int(config.get('games',200))
    seed0=int(config.get('seed',12345))
    p0_faction=config.get('p0_faction','UNE')
    p1_faction=config.get('p1_faction','XENOS')
    d0_name=config.get('difficulty0','normal')
    d1_name=config.get('difficulty1','normal')
    max_actions=int(config.get('max_actions',2000))
    deck0 = _load_deck_file(config['deck0_file'], cards_by_id) if config.get('deck0_file') else None
    deck1 = _load_deck_file(config['deck1_file'], cards_by_id) if config.get('deck1_file') else None
    results=[]
    for i in range(n):
        r=run_one(cards,p0_faction,p1_faction,seed0+i,d0_name,d1_name,max_actions, deck0=deck0, deck1=deck1)
        results.append(r)
    agg=aggregate(results)
    report={
        'config':{k:v for k,v in config.items()},
        'summary':{k:v for k,v in agg.items() if k!='card_stats'},
        'card_stats':agg['card_stats'],
        'results':results,
    }
    return report

def write_reports(report, out_dir, label='sim'):
    out=Path(out_dir); out.mkdir(parents=True, exist_ok=True)
    json_path=out/f'{label}.json'
    csv_path=out/f'{label}_summary.csv'
    cards_csv=out/f'{label}_cards.csv'
    games_csv=out/f'{label}_games.csv'
    json_path.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding='utf-8')
    # summary csv
    with csv_path.open('w',newline='',encoding='utf-8') as f:
        w=csv.writer(f); w.writerow(['metric','value'])
        for k,v in report['summary'].items():
            w.writerow([k, json.dumps(v, ensure_ascii=False) if isinstance(v,(list,dict)) else v])
    with cards_csv.open('w',newline='',encoding='utf-8') as f:
        cols=['card_id','games','wins','win_rate','times_played']
        w=csv.DictWriter(f, fieldnames=cols); w.writeheader()
        for row in report['card_stats']:
            w.writerow({k:row.get(k,'') for k in cols})
    with games_csv.open('w',newline='',encoding='utf-8') as f:
        cols=['seed','winner','turns','actions','hp0','hp1','p0_faction','p1_faction','d0','d1']
        w=csv.DictWriter(f, fieldnames=cols); w.writeheader()
        for r in report['results']:
            w.writerow({k:r.get(k,'') for k in cols})
    return {'json':str(json_path),'summary_csv':str(csv_path),'cards_csv':str(cards_csv),'games_csv':str(games_csv)}

def compare_reports(r1, r2):
    s1=r1['summary']; s2=r2['summary']
    keys=['p0_win_rate','p1_win_rate','avg_turns','p90_turns','draw_rate']
    delta={k: round(float(s2.get(k,0))-float(s1.get(k,0)),4) for k in keys}
    return {'config_a':r1.get('config',{}),'config_b':r2.get('config',{}),'delta_b_minus_a':delta}

def main():
    ap=argparse.ArgumentParser(description='Project Nexus balance simulator')
    ap.add_argument('--cards', default='game/data/cards/core_set.json')
    ap.add_argument('--games', type=int, default=200)
    ap.add_argument('--seed', type=int, default=12345)
    ap.add_argument('--p0-faction', default='UNE')
    ap.add_argument('--p1-faction', default='XENOS')
    ap.add_argument('--difficulty0', default='normal')
    ap.add_argument('--difficulty1', default='normal')
    ap.add_argument('--max-actions', type=int, default=2000)
    ap.add_argument('--deck0-file', default=None, help='JSON list of card IDs or {"ids":[...]}')
    ap.add_argument('--deck1-file', default=None, help='JSON list of card IDs or {"ids":[...]}')
    ap.add_argument('--config', default=None, help='JSON config file with simulation fields')
    ap.add_argument('--out', default='tools/reports')
    ap.add_argument('--label', default='sim')
    ap.add_argument('--compare-p1-faction', default=None)
    ap.add_argument('--compare-difficulty1', default=None)
    ap.add_argument('--compare-deck1-file', default=None)
    args=ap.parse_args()
    cfg={'cards_path':args.cards,'games':args.games,'seed':args.seed,'p0_faction':args.p0_faction,'p1_faction':args.p1_faction,'difficulty0':args.difficulty0,'difficulty1':args.difficulty1,'max_actions':args.max_actions}
    if args.config:
        loaded=json.loads(Path(args.config).read_text(encoding='utf-8'))
        cfg.update(loaded)
    if args.deck0_file: cfg['deck0_file']=args.deck0_file
    if args.deck1_file: cfg['deck1_file']=args.deck1_file
    report=simulate(cfg)
    paths=write_reports(report,args.out,args.label)
    print(json.dumps({'summary':report['summary'],'paths':paths}, ensure_ascii=False))
    if args.compare_p1_faction or args.compare_difficulty1 or args.compare_deck1_file:
        cfg2=dict(cfg)
        if args.compare_p1_faction: cfg2['p1_faction']=args.compare_p1_faction
        if args.compare_difficulty1: cfg2['difficulty1']=args.compare_difficulty1
        if args.compare_deck1_file: cfg2['deck1_file']=args.compare_deck1_file
        report2=simulate(cfg2)
        paths2=write_reports(report2,args.out,args.label+'_compare')
        comp=compare_reports(report,report2)
        comp_path=Path(args.out)/(args.label+'_comparison.json')
        comp_path.write_text(json.dumps(comp,indent=2,ensure_ascii=False),encoding='utf-8')
        print(json.dumps({'comparison':comp,'paths_compare':paths2,'comparison_json':str(comp_path)}, ensure_ascii=False))

if __name__=='__main__':
    main()
