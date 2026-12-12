import json, copy, random
from pathlib import Path

def load_cards(path):
    data = json.loads(Path(path).read_text(encoding='utf-8'))
    by_id={}
    for c in data:
        by_id[c['id']] = c
    return data, by_id

def cards_by_faction(cards, faction):
    return [c for c in cards if c.get('faction') == faction]

def build_deck(cards, faction, rng=None, size=30, max_copies=2, legendary_copies=1, include_neutral=True):
    pool = [c for c in cards if c.get('faction') == faction]
    if include_neutral:
        pool += [c for c in cards if c.get('faction') == 'NEUTRAL']
    # deterministic order: sort by cost,id then shuffle if rng
    pool = sorted(pool, key=lambda c:(int(c.get('cost',0)), str(c.get('id',''))))
    if rng is not None:
        rng.shuffle(pool)
    deck=[]
    attempts=0
    i=0
    while len(deck) < size and pool and attempts < 5000:
        card = pool[i % len(pool)]
        cid = card.get('id')
        copies=sum(1 for d in deck if d.get('id')==cid)
        limit = legendary_copies if str(card.get('rarity',''))=='legendary' else max_copies
        if copies < limit:
            deck.append(copy.deepcopy(card))
        i+=1; attempts+=1
    if len(deck) != size:
        # fallback: fill ignoring copies except hard cap 3
        for card in pool:
            while len(deck) < size and sum(1 for d in deck if d.get('id')==card.get('id')) < 3:
                deck.append(copy.deepcopy(card))
            if len(deck)>=size: break
    return deck[:size]

def deck_summary(deck):
    from collections import Counter
    return dict(Counter([c['id'] for c in deck]))
