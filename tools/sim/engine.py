import copy
import json
import random
from dataclasses import dataclass, field
from typing import Any

MAX_ENERGY = 10
MAX_BOARD = 5
MAX_HAND = 10
STARTING_HP = 30
STARTING_HAND = 3
DECK_SIZE = 30

def _err(reason):
    return {"ok": False, "reason": reason}

def _ok(data=None):
    r = {"ok": True}
    if data:
        r.update(data)
    return r

class RNG:
    # Simple LCG-like? No - need deterministic but not required to match Godot.
    def __init__(self, seed=0):
        self._r = random.Random(seed)
    def randi_range(self, a,b):
        return self._r.randint(a,b)
    def shuffle(self, arr):
        self._r.shuffle(arr)

class GameState:
    def __init__(self):
        self.players=[PlayerState(0,'Player 1'), PlayerState(1,'Player 2')]
        self.current_player_index=0
        self.turn_number=1
        self.phase='mulligan'
        self.winner_index=-1
        self.rng_seed=0
        self.rng=RNG(0)
        self.next_instance_id=1
        self.event_log=[]
        self.config={
            'fatigue_incremental':True,
            'starting_hand_size':STARTING_HAND,
            'max_hand':MAX_HAND,
            'max_board':MAX_BOARD,
            'max_energy':MAX_ENERGY,
            'starting_hp':STARTING_HP,
        }
    def current_player(self): return self.players[self.current_player_index]
    def opponent_player(self): return self.players[1-self.current_player_index]
    def player(self,idx): return self.players[idx]
    def is_ended(self): return self.phase=='ended'
    def log_event(self, type, data=None):
        e = dict(data or {})
        e['type']=type; e['turn']=self.turn_number; e['player']=self.current_player_index
        self.event_log.append(e)
    def alloc_instance_id(self):
        i=self.next_instance_id; self.next_instance_id+=1; return i
    def set_seed(self, seed):
        self.rng_seed=seed; self.rng=RNG(seed)

class PlayerState:
    def __init__(self, idx=0, name=''):
        self.player_index=idx; self.name=name; self.faction=''
        self.hp=STARTING_HP; self.max_hp=STARTING_HP
        self.energy=0; self.max_energy=0; self.shield=0
        self.deck=[]; self.hand=[]; self.board=[]; self.graveyard=[]
        self.fatigue_damage=0; self.deck_card_ids=[]
    def reset_for_game(self):
        self.hp=self.max_hp; self.energy=0; self.max_energy=0; self.shield=0
        self.hand=[]; self.board=[]; self.graveyard=[]; self.fatigue_damage=0
    def can_pay(self,cost): return self.energy>=cost
    def spend_energy(self,amount): self.energy=max(0,self.energy-amount)
    def add_energy_cap(self,amount=1,cap=10): self.max_energy=min(cap,self.max_energy+amount)
    def refill_energy(self): self.energy=self.max_energy
    def is_alive(self): return self.hp>0
    def board_has_space(self,max_slots=5): return len(self.board)<max_slots

class DeckManager:
    def __init__(self,state): self._state=state
    def shuffle_deck(self, player_index):
        deck=self._state.players[player_index].deck
        # Fisher-Yates using rng
        for i in range(len(deck)-1,0,-1):
            j=self._state.rng.randi_range(0,i)
            deck[i],deck[j]=deck[j],deck[i]
    def draw_card(self, player_index):
        p=self._state.players[player_index]
        if not p.deck:
            self._apply_fatigue(p)
            return {'ok':False,'reason':'fatigue'}
        card=p.deck.pop() # pop_back
        max_hand=int(self._state.config.get('max_hand',MAX_HAND))
        if len(p.hand)>=max_hand:
            p.graveyard.append(card)
            self._state.log_event('card_burned',{'player_index':player_index,'card_id':card.get('id','')})
            return {'ok':True,'burned':True,'card':card}
        p.hand.append(card)
        self._state.log_event('card_drawn',{'player_index':player_index,'card_id':card.get('id','')})
        return {'ok':True,'burned':False,'card':card}
    def draw_starting_hand(self, player_index):
        count=int(self._state.config.get('starting_hand_size',STARTING_HAND))
        for _ in range(count): self.draw_card(player_index)
    def _apply_fatigue(self,p):
        p.fatigue_damage += 1
        dmg=p.fatigue_damage
        p.hp -= dmg
        self._state.log_event('fatigue',{'player_index':p.player_index,'damage':dmg,'hp':p.hp})

class BoardManager:
    def __init__(self,state): self._state=state
    def can_summon(self, player_index):
        max_board=int(self._state.config.get('max_board',MAX_BOARD))
        return len(self._state.players[player_index].board) < max_board
    def summon_unit(self, player_index, card):
        p=self._state.players[player_index]
        if not self.can_summon(player_index):
            return {'ok':False,'reason':'board_full'}
        unit={
            'instance_id': self._state.alloc_instance_id(),
            'card_id': str(card.get('id','')),
            'name': str(card.get('name','')),
            'faction': str(card.get('faction','')),
            'cost': int(card.get('cost',0)),
            'attack': int(card.get('attack',0)),
            'health': int(card.get('health',0)),
            'max_health': int(card.get('health',0)),
            'can_attack': False,
            'attacks_this_turn': 0,
            'shield': 0,
            'effects': copy.deepcopy(card.get('effects',[])),
            'text': str(card.get('text','')),
        }
        p.board.append(unit)
        self._state.log_event('unit_summoned',{'player_index':player_index,'card_id':unit['card_id'],'instance_id':unit['instance_id']})
        return {'ok':True,'unit':unit}
    def remove_dead(self):
        removed=[]
        for i in range(len(self._state.players)):
            p=self._state.players[i]
            alive=[]
            for unit in p.board:
                if int(unit.get('health',0)) <= 0:
                    p.graveyard.append(unit)
                    removed.append({'player_index':i,'unit':unit})
                    self._state.log_event('unit_died',{'player_index':i,'card_id':unit.get('card_id',''),'instance_id':unit.get('instance_id',-1)})
                else:
                    alive.append(unit)
            p.board=alive
        return removed
    def get_unit(self, player_index, board_index):
        board=self._state.players[player_index].board
        if board_index < 0 or board_index >= len(board): return {}
        return board[board_index]
    def reset_attacks_for_turn(self, player_index):
        for unit in self._state.players[player_index].board:
            unit['can_attack']=True
            unit['attacks_this_turn']=0
