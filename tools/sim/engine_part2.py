import copy
from .engine import _ok,_err, DeckManager

class ActionValidator:
    def __init__(self,state): self._state=state
    def can_start_game(self):
        if self._state.phase=='ended': return _err('game_ended')
        if self._state.phase=='main': return _err('game_already_started')
        return _ok()
    def can_play_card(self, player_index, hand_index, target=None):
        target = target or {}
        base=self._base_action_check(player_index)
        if not base.get('ok'): return base
        p=self._state.players[player_index]
        if hand_index < 0 or hand_index >= len(p.hand): return _err('invalid_hand_index')
        card=p.hand[hand_index]
        cost=int(card.get('cost',0))
        if p.energy < cost: return _err('not_enough_energy')
        card_type=str(card.get('type',''))
        if card_type=='unit':
            max_board=int(self._state.config.get('max_board',5))
            if len(p.board) >= max_board: return _err('board_full')
        elif card_type=='technology':
            needs=self._effect_needs_target(card)
            if needs and not target: return _err('target_required')
            if needs:
                tr=self.validate_target(player_index, card, target)
                if not tr.get('ok'): return tr
        else:
            return _err('unknown_card_type')
        return _ok({'card':card})
    def can_attack(self, player_index, attacker_board_index, target):
        base=self._base_action_check(player_index)
        if not base.get('ok'): return base
        p=self._state.players[player_index]
        if attacker_board_index < 0 or attacker_board_index >= len(p.board): return _err('invalid_attacker_index')
        attacker=p.board[attacker_board_index]
        if not bool(attacker.get('can_attack',False)): return _err('attacker_cannot_attack')
        if int(attacker.get('attacks_this_turn',0)) >= 1: return _err('attacker_already_attacked')
        tr=self.validate_attack_target(player_index,target)
        if not tr.get('ok'): return tr
        return _ok({'attacker':attacker})
    def can_end_turn(self, player_index):
        return self._base_action_check(player_index)
    def validate_attack_target(self, player_index, target):
        ttype=str(target.get('type',''))
        opp=1-player_index
        if ttype=='commander':
            tidx=int(target.get('player_index',opp))
            if tidx!=opp: return _err('invalid_target_commander')
            return _ok()
        if ttype=='unit':
            tidx=int(target.get('player_index',opp))
            if tidx!=opp: return _err('invalid_target_owner')
            bidx=int(target.get('board_index',-1))
            if bidx < 0 or bidx >= len(self._state.players[tidx].board): return _err('invalid_target_index')
            return _ok()
        return _err('invalid_target_type')
    def validate_target(self, player_index, card, target):
        for eff in card.get('effects',[]):
            if not isinstance(eff,dict): continue
            t=str(eff.get('target',''))
            if t=='': continue
            return self._validate_effect_target(player_index,t,target)
        return _ok()
    def _validate_effect_target(self, player_index, target_spec, target):
        ttype=str(target.get('type',''))
        tidx=int(target.get('player_index',-1))
        opp=1-player_index
        if target_spec=='enemy_unit_or_commander':
            if ttype=='commander' and tidx==opp: return _ok()
            if ttype=='unit' and tidx==opp: return self._validate_unit_target(tidx,target)
            return _err('invalid_target')
        if target_spec=='enemy_unit':
            if ttype=='unit' and tidx==opp: return self._validate_unit_target(tidx,target)
            return _err('invalid_target')
        if target_spec=='enemy_commander':
            if ttype=='commander' and tidx==opp: return _ok()
            return _err('invalid_target')
        if target_spec=='friendly_unit':
            if ttype=='unit' and tidx==player_index: return self._validate_unit_target(tidx,target)
            return _err('invalid_target')
        if target_spec=='friendly_commander':
            if ttype=='commander' and tidx==player_index: return _ok()
            return _err('invalid_target')
        if target_spec=='friendly_unit_or_commander':
            if ttype=='commander' and tidx==player_index: return _ok()
            if ttype=='unit' and tidx==player_index: return self._validate_unit_target(tidx,target)
            return _err('invalid_target')
        if target_spec in ('all_enemy_units','all_units','none'): return _ok()
        return _err('unknown_target_spec')
    def _validate_unit_target(self, player_index, target):
        bidx=int(target.get('board_index',-1))
        if bidx < 0 or bidx >= len(self._state.players[player_index].board): return _err('invalid_target_index')
        return _ok()
    def _effect_needs_target(self, card):
        for eff in card.get('effects',[]):
            if not isinstance(eff,dict): continue
            t=str(eff.get('target',''))
            if t in ['enemy_unit_or_commander','enemy_unit','enemy_commander','friendly_unit','friendly_commander','friendly_unit_or_commander']:
                return True
        return False
    def _base_action_check(self, player_index):
        if self._state.is_ended(): return _err('game_ended')
        if self._state.phase!='main': return _err('invalid_phase')
        if player_index != self._state.current_player_index: return _err('not_your_turn')
        if player_index < 0 or player_index > 1: return _err('invalid_player')
        return _ok()

class EffectResolver:
    def __init__(self,state,board): self._state=state; self._board=board
    def resolve_effects(self, player_index, card, target=None):
        target=target or {}
        events=[]
        for eff in card.get('effects',[]):
            if not isinstance(eff,dict): continue
            for item in self._resolve_one(player_index,eff,target):
                events.append(item)
        return events
    def _resolve_one(self, player_index, effect, target):
        t=str(effect.get('type',''))
        if t=='damage': return self._apply_damage(player_index,effect,target)
        if t=='aoe_damage': return self._apply_aoe_damage(player_index,effect)
        if t=='heal': return self._apply_heal(player_index,effect,target)
        if t=='draw': return self._apply_draw(player_index,effect)
        if t=='shield': return self._apply_shield(player_index,effect,target)
        if t=='buff': return self._apply_buff(player_index,effect,target)
        return [{'type':'effect_ignored','reason':'unknown_effect','effect_type':t}]
    def _apply_damage(self, player_index, effect, target):
        amount=max(0,int(effect.get('amount',0)))
        actual_target=target
        if not actual_target: return [{'type':'effect_failed','reason':'missing_target'}]
        ttype=str(actual_target.get('type',''))
        if ttype=='commander':
            pidx=int(actual_target.get('player_index',-1))
            if pidx<0 or pidx>1: return [{'type':'effect_failed','reason':'invalid_target'}]
            # apply through commander damage to handle shield
            remaining=self.apply_damage_to_commander(pidx, amount, log_event=False)
            self._state.log_event('damage_commander',{'target_player':pidx,'amount':amount,'hp':self._state.players[pidx].hp})
            return [{'type':'damage_commander','target_player':pidx,'amount':amount}]
        if ttype=='unit':
            pidx=int(actual_target.get('player_index',-1)); bidx=int(actual_target.get('board_index',-1))
            unit=self._board.get_unit(pidx,bidx)
            if not unit: return [{'type':'effect_failed','reason':'invalid_target'}]
            self._apply_damage_to_unit(unit,amount)
            self._state.log_event('damage_unit',{'target_player':pidx,'board_index':bidx,'amount':amount,'health':unit.get('health',0)})
            return [{'type':'damage_unit','target_player':pidx,'board_index':bidx,'amount':amount}]
        return [{'type':'effect_failed','reason':'invalid_target_type'}]
    def _apply_aoe_damage(self, player_index, effect):
        amount=max(0,int(effect.get('amount',0)))
        target_spec=str(effect.get('target','all_enemy_units'))
        events=[]
        targets=[1-player_index] if target_spec!='all_units' else [0,1]
        for pidx in targets:
            for i in range(len(self._state.players[pidx].board)):
                unit=self._state.players[pidx].board[i]
                self._apply_damage_to_unit(unit,amount)
                events.append({'type':'damage_unit','target_player':pidx,'board_index':i,'amount':amount})
        self._state.log_event('aoe_damage',{'amount':amount,'target':target_spec})
        return events
    def _apply_heal(self, player_index, effect, target):
        amount=max(0,int(effect.get('amount',0)))
        target_spec=str(effect.get('target','friendly_commander'))
        actual=target
        if not actual:
            if target_spec=='friendly_commander': actual={'type':'commander','player_index':player_index}
            elif target_spec=='enemy_commander': actual={'type':'commander','player_index':1-player_index}
            else: return [{'type':'effect_failed','reason':'missing_target'}]
        ttype=str(actual.get('type',''))
        if ttype=='commander':
            pidx=int(actual.get('player_index',player_index))
            p=self._state.players[pidx]
            before=p.hp; p.hp=min(p.max_hp,p.hp+amount); healed=p.hp-before
            self._state.log_event('heal_commander',{'target_player':pidx,'amount':healed})
            return [{'type':'heal_commander','target_player':pidx,'amount':healed}]
        if ttype=='unit':
            pidx=int(actual.get('player_index',player_index)); bidx=int(actual.get('board_index',-1))
            unit=self._board.get_unit(pidx,bidx)
            if not unit: return [{'type':'effect_failed','reason':'invalid_target'}]
            before=int(unit.get('health',0)); max_h=int(unit.get('max_health',before))
            unit['health']=min(max_h,before+amount); healed=int(unit['health'])-before
            self._state.log_event('heal_unit',{'target_player':pidx,'board_index':bidx,'amount':healed})
            return [{'type':'heal_unit','target_player':pidx,'board_index':bidx,'amount':healed}]
        return [{'type':'effect_failed','reason':'invalid_target_type'}]
    def _apply_draw(self, player_index, effect):
        amount=max(0,int(effect.get('amount',0))); events=[]; deck=DeckManager(self._state)
        for _ in range(amount): events.append({'type':'draw','result':deck.draw_card(player_index)})
        return events
    def _apply_shield(self, player_index, effect, target):
        amount=max(0,int(effect.get('amount',0)))
        target_spec=str(effect.get('target','friendly_unit'))
        actual=target
        if not actual:
            if target_spec=='friendly_commander': actual={'type':'commander','player_index':player_index}
            else: return [{'type':'effect_failed','reason':'missing_target'}]
        ttype=str(actual.get('type',''))
        if ttype=='unit':
            pidx=int(actual.get('player_index',player_index)); bidx=int(actual.get('board_index',-1))
            unit=self._board.get_unit(pidx,bidx)
            if not unit: return [{'type':'effect_failed','reason':'invalid_target'}]
            unit['shield']=int(unit.get('shield',0))+amount
            self._state.log_event('shield_unit',{'target_player':pidx,'board_index':bidx,'amount':amount})
            return [{'type':'shield_unit','target_player':pidx,'board_index':bidx,'amount':amount}]
        if ttype=='commander':
            pidx=int(actual.get('player_index',player_index)); p=self._state.players[pidx]; p.shield += amount
            self._state.log_event('shield_commander',{'target_player':pidx,'amount':amount,'shield':p.shield})
            return [{'type':'shield_commander','target_player':pidx,'amount':amount}]
        return [{'type':'effect_failed','reason':'invalid_target_type'}]
    def _apply_buff(self, player_index, effect, target):
        atk_bonus=int(effect.get('attack',0)); hp_bonus=int(effect.get('health',0))
        if not target: return [{'type':'effect_failed','reason':'missing_target'}]
        pidx=int(target.get('player_index',player_index)); bidx=int(target.get('board_index',-1))
        unit=self._board.get_unit(pidx,bidx)
        if not unit: return [{'type':'effect_failed','reason':'invalid_target'}]
        unit['attack']=int(unit.get('attack',0))+atk_bonus
        unit['health']=int(unit.get('health',0))+hp_bonus
        unit['max_health']=int(unit.get('max_health',0))+hp_bonus
        self._state.log_event('buff_unit',{'target_player':pidx,'board_index':bidx,'attack':atk_bonus,'health':hp_bonus})
        return [{'type':'buff_unit','target_player':pidx,'board_index':bidx,'attack':atk_bonus,'health':hp_bonus}]
    def apply_damage_to_commander(self, player_index, amount, log_event=True):
        p=self._state.players[player_index]
        remaining=max(0,amount)
        shield=p.shield
        if shield>0:
            absorbed=min(shield,remaining)
            p.shield=shield-absorbed; remaining-=absorbed
            if log_event: self._state.log_event('shield_absorbed',{'player_index':player_index,'absorbed':absorbed,'shield_left':p.shield})
        if remaining>0:
            p.hp -= remaining
            # caller logs when needed
        return remaining
    def _apply_damage_to_unit(self, unit, amount):
        remaining=max(0,amount)
        shield=int(unit.get('shield',0))
        if shield>0:
            absorbed=min(shield,remaining)
            unit['shield']=shield-absorbed; remaining-=absorbed
        if remaining>0:
            unit['health']=int(unit.get('health',0))-remaining
