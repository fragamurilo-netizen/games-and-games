import json
FIM="Same framing: head and bare shoulders centered, whole head visible with space above, frontal view. Real unretouched studio photograph, natural skin texture with visible pores, plain light gray seamless background, one large frontal softbox, soft even exposure, neutral white balance, 85mm lens."
X={
"riso":"laughing with a natural broad open smile showing the upper teeth, cheeks raised, crow's feet",
"sorriso":"a gentle closed-mouth smile, lip corners raised",
"raiva":"an intense angry stare: eyebrows pulled down and together, frown lines between the brows, narrowed eyes, tense closed lips",
"tristeza":"a sad expression: inner eyebrows raised, lip corners pulled down, watery eyes",
"surpresa":"a surprised expression: eyebrows raised high, eyes wide open, mouth slightly open",
"medo":"a fearful expression: raised tense eyebrows, wide eyes, lips stretched sideways",
"dor":"a painful grimace: eyes squeezed almost shut, brows lowered, clenched teeth visible, wrinkled nose",
"cansaco":"an exhausted expression: heavy half-closed eyelids, slack face, mouth slightly open",
"suspeita":"a suspicious skeptical look with one eyebrow raised and the other lowered, lips pressed to one side",
"grito":"shouting with the mouth wide open, teeth visible, furrowed brows",
"piscada":"eyes completely closed, relaxed neutral face",
"foco":"deep concentration: slightly squinted eyes, brows a little lowered, lips pressed together"}
A={"i19":"19 years old: smooth youthful skin, fuller soft face, no wrinkles","i42":"42 years old: slight forehead lines, light crow's feet, slightly deeper nasolabial folds","i55":"55 years old: visible forehead wrinkles, crow's feet, nasolabial folds, eye bags, slightly sagging jawline","i68":"68 years old: deep wrinkles all over, sagging cheeks and jowls, loose neck skin, eye bags, age spots, thin lips"}
E=[{"id":k,"texto":f"Photograph of this exact same person with {v}. Same identity, same pose, same bald head, same skin and same lighting. {FIM}"} for k,v in X.items()]
E+=[{"id":k,"texto":f"Photograph of this exact same person at a different age, now {v}. Same identity, same bone structure, same pose, same bald head, neutral expression with mouth closed, looking at the camera, same lighting. {FIM}"} for k,v in A.items()]
json.dump(E,open("/opt/w/prod/expr.json","w"),indent=1)
json.dump(json.load(open("/opt/w/prod/pessoas.json"))+json.load(open("/opt/w/prod/cabelos.json"))+E+json.load(open("/opt/w/edic.json")),open("/opt/w/prod/todos.json","w"))
