import json
FIM="Same framing: head and bare shoulders centered, whole head visible with space above, straight frontal view, looking at the camera. Real unretouched studio photograph, natural skin texture with visible pores, plain light gray seamless background, one large frontal softbox, soft even exposure, neutral white balance, 85mm lens."
E={
"careca_m":"Photograph of this exact same man, identical facial features and identity, with a completely shaved bald head and a freshly clean-shaven face without beard or mustache, shirtless with natural neck and shoulders. Neutral expression, mouth closed. "+FIM,
"careca_f":"Photograph of this exact same woman, identical facial features and identity, with a completely shaved bald head, no makeup, wearing a plain black strapless athletic top, natural neck and shoulders. Neutral expression, mouth closed. "+FIM,
"foto_m":"Photograph of this exact same man, identical facial features and identity, same hairstyle and same facial hair, shirtless with natural neck and shoulders. Neutral expression, mouth closed. "+FIM,
"foto_f":"Photograph of this exact same woman, identical facial features and identity, same hairstyle, no makeup, wearing a plain black strapless athletic top, natural neck and shoulders. Neutral expression, mouth closed. "+FIM,
"velho":"Photograph of this exact same person 30 years older, now 58 years old: aged sagging skin, deep forehead wrinkles, crow's feet, nasolabial folds, eye bags, loose jawline and neck skin. Same identity and same pose. "+FIM,
"sorriso":"Photograph of this exact same person with a natural broad smile showing the upper teeth, cheeks raised, crow's feet. Same identity, same pose and same lighting. "+FIM,
"raiva":"Photograph of this exact same person with an intense angry fighter stare: eyebrows pulled down and together, frown lines, narrowed eyes, clenched jaw, mouth closed. Same identity, same pose and same lighting. "+FIM,
}
json.dump([{"id":k,"texto":v} for k,v in E.items()],open("/opt/w/edic.json","w"))
L=[("v000c","careca_m","velhos/todo_000.png"),("v040c","careca_m","velhos/todo_040.png"),("v164c","careca_f","velhos/todo_164.png"),("v130f","foto_m","velhos/todo_130.png"),("a2c","careca_m","teste/a2.png"),("m0velho","velho","teste2/tm000.png"),("m0sorriso","sorriso","teste2/tm000.png"),("m0raiva","raiva","teste2/tm000.png")]
json.dump([{"id":a,"emb":b,"ref":["/opt/w/"+c],"w":512,"h":512,"semente":11} for a,b,c in L],open("/opt/w/t3.json","w"))
