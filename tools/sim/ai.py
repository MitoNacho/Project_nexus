import copy

def choose_action(engine, player_index, difficulty='normal'):
    state = engine.state
    if state.is_ended() or state.current_player_index != player_index:
        return {'type':'end_turn'}
    actions = engine.get_legal_actions(player_index)
    if not actions:
        return {'type':'end_turn'}
    play_actions=[]; attack_actions=[]
    for a in actions:
        t=str(a.get('type',''))
        if t=='play_card': play_actions.append(a)
        elif t=='attack': attack_actions.append(a)
    if difficulty=='easy':
        return _choose_easy(engine,player_index,play_actions,attack_actions)
    if difficulty=='hard':
        return _choose_hard(engine,player_index,play_actions,attack_actions)
    return _choose_normal(engine,player_index,play_actions,attack_actions)

def _attach_target_if_needed(engine, player_index, action):
    result=copy.deepcopy(action)
    if str(result.get('type',''))!='play_card': return result
    if 'target' in result and result['target']: return result
    idx=int(result.get('hand_index',-1))
    if idx < 0 or idx >= len(engine.state.players[player_index].hand): return result
    card = engine.state.players[player_index].hand[idx]
    target=_pick_target(engine,player_index,card)
    if target:
        result['target']=target
    return result

def _pick_target(engine, player_index, card):
    for eff in card.get('effects',[]):
        ts=str(eff.get('target',''))
        if ts=='enemy_commander':
            return {'type':'commander','player_index':1-player_index}
        if ts=='friendly_commander':
            return {'type':'commander','player_index':player_index}
        if ts=='enemy_unit_or_commander':
            enemies=engine.state.players[1-player_index].board
            if enemies:
                best_i=0; best_a=-1
                for i,en in enumerate(enemies):
                    a=int(en.get('attack',0))
                    if a>best_a: best_a=a; best_i=i
                return {'type':'unit','player_index':1-player_index,'board_index':best_i}
            return {'type':'commander','player_index':1-player_index}
        if ts=='enemy_unit':
            enemies=engine.state.players[1-player_index].board
            if enemies: return {'type':'unit','player_index':1-player_index,'board_index':0}
            return {}
        if ts=='friendly_unit':
            allies=engine.state.players[player_index].board
            if allies:
                best_i=0; best_s=-1
                for i,al in enumerate(allies):
                    s=int(al.get('attack',0))+int(al.get('health',0))
                    if s>best_s: best_s=s; best_i=i
                return {'type':'unit','player_index':player_index,'board_index':best_i}
            return {}
        if ts=='friendly_unit_or_commander':
            allies=engine.state.players[player_index].board
            if allies: return {'type':'unit','player_index':player_index,'board_index':0}
            return {'type':'commander','player_index':player_index}
    return {}

def _choose_easy(engine, player_index, plays, attacks):
    if plays:
        return _attach_target_if_needed(engine,player_index,plays[0])
    if attacks:
        roll=engine.state.rng.randi_range(0,99)
        if roll < 30:
            return {'type':'end_turn'}
        for at in attacks:
            if str(at.get('target',{}).get('type',''))=='commander':
                return at
        return attacks[0]
    return {'type':'end_turn'}

def _choose_normal(engine, player_index, plays, attacks):
    if plays:
        best=plays[0]; best_cost=-1
        for a in plays:
            idx=int(a.get('hand_index',-1)); cost=0
            if 0 <= idx < len(engine.state.players[player_index].hand):
                cost=int(engine.state.players[player_index].hand[idx].get('cost',0))
            if cost>best_cost: best_cost=cost; best=a
        return _attach_target_if_needed(engine,player_index,best)
    if attacks:
        kill=None; face=None
        for a in attacks:
            target=a.get('target',{})
            if str(target.get('type',''))=='commander':
                face=a
            elif str(target.get('type',''))=='unit':
                atk_idx=int(a.get('attacker_board_index',-1))
                def_idx=int(target.get('board_index',-1))
                attacker=engine.state.players[player_index].board[atk_idx]
                defender=engine.state.players[1-player_index].board[def_idx]
                atk=int(attacker.get('attack',0)); def_hp=int(defender.get('health',0))
                def_atk=int(defender.get('attack',0)); atk_hp=int(attacker.get('health',0))
                if atk>=def_hp and (def_atk < atk_hp or atk > def_atk):
                    kill=a; break
        if kill: return kill
        if face: return face
        return attacks[0]
    return {'type':'end_turn'}

def _choose_hard(engine, player_index, plays, attacks):
    if plays:
        best=None; best_score=-9999
        for a in plays:
            idx=int(a.get('hand_index',-1))
            if idx < 0 or idx >= len(engine.state.players[player_index].hand): continue
            card=engine.state.players[player_index].hand[idx]
            score=int(card.get('cost',0))*10
            ctype=str(card.get('type',''))
            if ctype=='unit': score += int(card.get('attack',0))+int(card.get('health',0))
            for eff in card.get('effects',[]):
                et=str(eff.get('type',''))
                if et=='draw': score += 8
                elif et=='aoe_damage':
                    enemies=len(engine.state.players[1-player_index].board); score += enemies*3
                elif et=='heal':
                    if engine.state.players[player_index].hp < 20: score += 6
                elif et=='damage': score += 4
                elif et=='buff':
                    if len(engine.state.players[player_index].board) > 0: score += 5
                elif et=='shield': score += 3
            if score>best_score: best_score=score; best=a
        if best is None: best=plays[0]
        return _attach_target_if_needed(engine,player_index,best)
    face=None; best_attack=None; best_attack_score=-9999
    for a in attacks:
        target=a.get('target',{}); atk_idx=int(a.get('attacker_board_index',-1))
        if atk_idx < 0 or atk_idx >= len(engine.state.players[player_index].board): continue
        attacker=engine.state.players[player_index].board[atk_idx]; atk=int(attacker.get('attack',0))
        if str(target.get('type',''))=='commander':
            face=a
            enemy_hp=engine.state.players[1-player_index].hp
            if atk >= enemy_hp: return a
            continue
        def_idx=int(target.get('board_index',-1))
        if def_idx < 0 or def_idx >= len(engine.state.players[1-player_index].board): continue
        defender=engine.state.players[1-player_index].board[def_idx]
        def_hp=int(defender.get('health',0)); def_atk=int(defender.get('attack',0)); atk_hp=int(attacker.get('health',0))
        score=0
        if atk>=def_hp:
            score += 5
            if def_atk < atk_hp: score += 3
            elif def_atk >= atk_hp: score -= 1
        else:
            score -= 2
        score += int(defender.get('attack',0))
        if score>best_attack_score: best_attack_score=score; best_attack=a
    if best_attack_score >= 3 and best_attack: return best_attack
    if face: return face
    if best_attack: return best_attack
    return {'type':'end_turn'}
