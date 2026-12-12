import copy
from .engine import GameState, DeckManager, BoardManager, _ok, _err
from .engine_part2 import ActionValidator, EffectResolver

class CombatEngine:
    def __init__(self, game_state=None):
        self.state = game_state if game_state is not None else GameState()
        self.board = BoardManager(self.state)
        self.deck = DeckManager(self.state)
        self.validator = ActionValidator(self.state)
        self.effects = EffectResolver(self.state, self.board)

    def setup_game(self, player0_deck, player1_deck, seed_value=1, starting_player=0):
        if self.state.phase == 'main':
            return _err('game_already_started')
        self.state.set_seed(seed_value)
        self.state.current_player_index = starting_player
        self.state.turn_number = 1
        self.state.phase = 'main'
        self.state.winner_index = -1
        self.state.event_log = []
        for i in range(2):
            p = self.state.players[i]
            p.reset_for_game()
            p.hp = int(self.state.config.get('starting_hp', 30))
            p.max_hp = p.hp
            p.deck = []
            source = player0_deck if i == 0 else player1_deck
            for card in source:
                p.deck.append(copy.deepcopy(card))
            p.deck_card_ids = [str(c.get('id','')) for c in p.deck]
            if bool(self.state.config.get('shuffle_decks', True)):
                self.deck.shuffle_deck(i)
            self.deck.draw_starting_hand(i)
        self._begin_turn(self.state.current_player_index, True)
        self.state.log_event('game_started', {'starting_player': starting_player, 'seed': seed_value})
        return _ok({'starting_player': starting_player})

    def play_card(self, player_index, hand_index, target=None):
        target = target or {}
        v = self.validator.can_play_card(player_index, hand_index, target)
        if not v.get('ok'): return v
        p = self.state.players[player_index]
        card = p.hand[hand_index]
        cost = int(card.get('cost',0))
        p.spend_energy(cost)
        p.hand.pop(hand_index)
        result_events = []
        card_type = str(card.get('type',''))
        if card_type == 'unit':
            sr = self.board.summon_unit(player_index, card)
            if not sr.get('ok'):
                p.hand.insert(hand_index, card)
                p.energy += cost
                return _err(str(sr.get('reason','summon_failed')))
            summoned = sr.get('unit',{})
            evs = self.effects.resolve_effects(player_index, card, target)
            result_events.extend(evs)
            self.board.remove_dead()
            self._check_win()
            self.state.log_event('card_played', {'player_index':player_index,'card_id':card.get('id',''),'card_type':card_type})
            return _ok({'events':result_events,'unit':summoned})
        elif card_type == 'technology':
            evs2 = self.effects.resolve_effects(player_index, card, target)
            result_events.extend(evs2)
            p.graveyard.append(card)
            self.board.remove_dead()
            self._check_win()
            self.state.log_event('card_played', {'player_index':player_index,'card_id':card.get('id',''),'card_type':card_type})
            return _ok({'events':result_events})
        return _err('unknown_card_type')

    def attack(self, player_index, attacker_board_index, target):
        v = self.validator.can_attack(player_index, attacker_board_index, target)
        if not v.get('ok'): return v
        p = self.state.players[player_index]
        attacker = p.board[attacker_board_index]
        atk_value = int(attacker.get('attack',0))
        ttype = str(target.get('type',''))
        result = {'events':[]}
        if ttype == 'commander':
            target_player = int(target.get('player_index', 1-player_index))
            self.effects.apply_damage_to_commander(target_player, atk_value)
            result['events'].append({'type':'attack_commander','attacker_instance':attacker.get('instance_id',-1),'target_player':target_player,'damage':atk_value})
        elif ttype == 'unit':
            target_player = int(target.get('player_index', 1-player_index))
            target_index = int(target.get('board_index', -1))
            defender = self.board.get_unit(target_player, target_index)
            if not defender:
                return _err('invalid_target')
            defender_atk = int(defender.get('attack',0))
            self._apply_damage_to_unit(attacker, defender_atk)
            self._apply_damage_to_unit(defender, atk_value)
            self.state.log_event('attack_unit', {'attacker_player':player_index,'attacker_instance':attacker.get('instance_id',-1),'target_player':target_player,'target_instance':defender.get('instance_id',-1),'damage_to_target':atk_value,'damage_to_attacker':defender_atk})
            result['events'].append({'type':'attack_unit','damage_to_target':atk_value,'damage_to_attacker':defender_atk})
        else:
            return _err('invalid_target_type')
        attacker['attacks_this_turn'] = int(attacker.get('attacks_this_turn',0)) + 1
        attacker['can_attack'] = False
        self.board.remove_dead()
        self._check_win()
        return _ok(result)

    def end_turn(self, player_index):
        v = self.validator.can_end_turn(player_index)
        if not v.get('ok'): return v
        self.state.log_event('turn_ended', {'player_index':player_index})
        self.state.current_player_index = 1 - self.state.current_player_index
        if self.state.current_player_index == 0:
            self.state.turn_number += 1
        self._begin_turn(self.state.current_player_index, False)
        self._check_win()
        return _ok({'current_player': self.state.current_player_index, 'turn_number': self.state.turn_number})

    def _begin_turn(self, player_index, is_first_turn):
        if self.state.is_ended(): return
        p = self.state.players[player_index]
        p.add_energy_cap(1, int(self.state.config.get('max_energy',10)))
        p.refill_energy()
        self.board.reset_attacks_for_turn(player_index)
        if not is_first_turn:
            self.deck.draw_card(player_index)
        else:
            pass
        self.state.phase = 'main'
        self.state.log_event('turn_started', {'player_index':player_index,'turn':self.state.turn_number,'max_energy':p.max_energy,'energy':p.energy})

    def _apply_damage_to_unit(self, unit, amount):
        remaining=max(0,amount)
        shield=int(unit.get('shield',0))
        if shield>0:
            absorbed=min(shield,remaining)
            unit['shield']=shield-absorbed; remaining-=absorbed
        if remaining>0:
            unit['health']=int(unit.get('health',0))-remaining

    def _check_win(self):
        if self.state.is_ended(): return
        p0=self.state.players[0]; p1=self.state.players[1]
        p0_dead=p0.hp<=0; p1_dead=p1.hp<=0
        if p0_dead and p1_dead:
            self.state.winner_index = 1 - self.state.current_player_index
            self.state.phase='ended'
            self.state.log_event('game_ended', {'winner':self.state.winner_index,'reason':'both_dead'})
        elif p1_dead:
            self.state.winner_index=0; self.state.phase='ended'
            self.state.log_event('game_ended', {'winner':0,'reason':'commander_dead'})
        elif p0_dead:
            self.state.winner_index=1; self.state.phase='ended'
            self.state.log_event('game_ended', {'winner':1,'reason':'commander_dead'})

    def get_legal_actions(self, player_index):
        actions=[]
        if player_index != self.state.current_player_index or self.state.is_ended() or self.state.phase != 'main':
            return actions
        p=self.state.players[player_index]
        for i in range(len(p.hand)):
            card=p.hand[i]
            v=self.validator.can_play_card(player_index, i, {})
            if v.get('ok'):
                actions.append({'type':'play_card','hand_index':i,'card_id':card.get('id','')})
            else:
                if str(v.get('reason',''))=='target_required':
                    actions.append({'type':'play_card','hand_index':i,'card_id':card.get('id',''),'requires_target':True})
        for i in range(len(p.board)):
            unit=p.board[i]
            if (not bool(unit.get('can_attack',False))) or int(unit.get('attacks_this_turn',0)) >= 1:
                continue
            actions.append({'type':'attack','attacker_board_index':i,'target':{'type':'commander','player_index':1-player_index}})
            for j in range(len(self.state.players[1-player_index].board)):
                actions.append({'type':'attack','attacker_board_index':i,'target':{'type':'unit','player_index':1-player_index,'board_index':j}})
        actions.append({'type':'end_turn'})
        return actions
