// Séance guidée : parcours en étapes (cochées selon ce que fait réellement l'élève) et quiz final.
// Ne modifie ni la simulation, ni le format des messages envoyés à l'application.
// Aucune réponse n'est donnée à l'avance ; aucun message de félicitation automatique.
(function () {
  'use strict';

  var PARCOURS = {
    focale_lentille: [
      ['Préparer le matériel', 'Place le banc optique, la règle, la source, l\'objet et la lentille.'],
      ['Allumer la source', 'Sans lumière, aucune image ne se forme.'],
      ['Obtenir une image nette', 'Place l\'écran (ou le miroir) et déplace les éléments jusqu\'à ce que l\'image soit nette.'],
      ['Mesurer', 'Lis les positions sur la règle et note-les dans le tableau.'],
      ['Calculer f\'', 'Calcule f\' pour chaque essai puis la valeur moyenne.'],
      ['Terminer la séance', 'Ouvre le bilan, puis réponds au quiz.']
    ],
    titrage_acide_base: [
      ['Protéger et fixer', 'Touche « Lunettes » pour les mettre, puis fais glisser « Molette de la pince » vers la droite pour serrer la pince de la burette.'],
      ['Préparer la burette', 'Soulève « Bécher de soude » au-dessus de l\'entonnoir et incline-le. Ouvre brièvement « Robinet » pour chasser la bulle, puis amène le niveau sur le trait 0.'],
      ['Prélever l\'acide', 'Avec « Pipette jaugée » : maintiens « Valve A », puis « Valve S » pour aspirer, ajuste avec « Valve E » sur le trait de jauge, puis touche la pipette au-dessus de l\'erlenmeyer.'],
      ['Ajouter l\'indicateur', 'Place « Compte-gouttes » au-dessus de l\'erlenmeyer et touche-le : 2 à 3 gouttes.'],
      ['Verser la soude', 'Fais glisser « Erlenmeyer » sous la pointe de la burette, puis glisse « Robinet » pour verser. Agite en cercles.'],
      ['Arrêter au virage', 'Ralentis près du changement de couleur et referme « Robinet » dès que la couleur reste.'],
      ['Lire le volume', 'Utilise « Zoom lecture », lis le bas du ménisque et note le volume dans le cahier.'],
      ['Calculer la concentration', 'Dans le cahier, utilise Ca x Va = Cb x Ve.'],
      ['Ranger et terminer', 'Rince avec « Pissette », puis ouvre le bilan et réponds au quiz.']
    ]
    ,
    lois_courant: [
      ["Régler l'alimentation", "Touche « Alimentation » pour la poser, puis fais glisser « Tension » pour régler la tension.", { a: 'regler_tension' }],
      ["Monter le circuit en série", "Appuie sur « Interrupteur K », puis sur « Résistance R1 » et « Résistance R2 » : glisse chacun sur un emplacement « en série » (l'un derrière l'autre). Laisse K ouvert.", { a: 'placer_materiel', n: 3 }],
      ["Mesurer en série", "Glisse « Ampèremètre » sur un point du circuit, ferme K en le touchant, lis le cadran et note la valeur. Recommence à deux autres points.", { a: 'mesurer', n: 3 }],
      ["Passer en dérivation", "Ouvre K, puis replace R1 et R2 sur les emplacements « en dérivation » (deux branches côte à côte).", { a: 'placer_materiel', n: 6 }],
      ["Mesurer dans les branches", "Mesure l'intensité avant le noeud, puis dans chaque branche, et note-les.", { a: 'mesurer', n: 6 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ],
    lois_tensions: [
      ["Régler l'alimentation", "Touche « Alimentation » pour la poser, puis fais glisser « Tension » pour régler la tension.", { a: 'regler_tension' }],
      ["Monter les résistors en série", "Glisse « Résistance R1 » et « Résistance R2 » sur les emplacements « en série ». Laisse K ouvert.", { a: 'placer_materiel', n: 3 }],
      ["Fermer K", "Touche « Interrupteur K » pour fermer le circuit.", { a: 'fermer_interrupteur' }],
      ["Mesurer les tensions en série", "Glisse « Voltmètre » aux bornes de R1, puis de R2, puis du générateur, et note chaque tension.", { a: 'mesurer', n: 3 }],
      ["Passer en dérivation", "Replace R1 et R2 « en dérivation », puis mesure U, U1 et U2 avec le voltmètre.", { a: 'mesurer', n: 5 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ],
    mesure_intensite: [
      ["Régler l'alimentation", "Touche « Alimentation » pour la poser, puis fais glisser « Tension » vers une valeur modérée.", { a: 'regler_tension' }],
      ["Monter le circuit en série", "Glisse « Résistance R1 », « Résistance R2 » et « Ampèremètre à aiguille » sur les emplacements proposés, K ouvert.", { a: 'placer_materiel', n: 3 }],
      ["Choisir le calibre", "Touche « Calibre » : commence par le plus grand, puis diminue.", { a: 'choisir_calibre' }],
      ["Fermer K et lire", "Touche « Interrupteur K » pour fermer, lis la déviation sur le cadran et note la mesure.", { a: 'mesurer', n: 1 }],
      ["Vérifier au multimètre", "Place le « Multimètre » dans le circuit et compare sa valeur avec le cadran.", { a: 'mesurer', n: 2 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ],
    mesure_tension_masse: [
      ["Monter le circuit", "Pose « Alimentation », « Interrupteur K », « Résistance R1 » et « Résistance R2 » sur les emplacements proposés.", { a: 'placer_materiel', n: 3 }],
      ["Brancher le voltmètre", "Glisse « Voltmètre à aiguille » ou « Multimètre » aux bornes d'un dipôle, puis touche « Calibre ».", { a: 'choisir_calibre' }],
      ["Mesurer les tensions", "Mesure la tension de R1, de R2 et du générateur, et note-les.", { a: 'mesurer', n: 3 }],
      ["Inverser les branchements", "Touche « Inverser V / COM » et observe ce qui change à l'affichage.", { a: 'inverser_branchement' }],
      ["Relier la masse", "Touche « COM vers N (masse) » pour relier la borne COM à la masse.", { a: 'relier_masse' }],
      ["Mesurer les potentiels", "Note les potentiels et compare-les avec les tensions mesurées.", { a: 'mesurer', n: 6 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ],
    migration_ions: [
      ["Se protéger et préparer le papier", "Touche « Gants » pour les mettre, puis « Papier-filtre imbibé » pour le poser.", { a: 'placer_materiel' }],
      ["Déposer les cristaux", "Touche « Spatule » puis chaque « Cristal » pour les déposer côte à côte sur le papier, K ouvert.", { a: 'deposer_cristal', n: 2 }],
      ["Monter le circuit", "Pose « Électrode A », « Électrode B », « Fils », « Alimentation », « Rhéostat » et « Ampèremètre », puis règle la tension.", { a: 'regler_tension' }],
      ["Fermer K", "Touche « Interrupteur K » pour fermer le circuit et note le courant.", { a: 'fermer_interrupteur' }],
      ["Laisser passer le courant", "Appuie sur « +10 min » sans toucher au montage et note la durée.", { a: 'mesurer', n: 1 }],
      ["Noter les observations", "Ouvre K, observe où sont les taches colorées et note-les dans le cahier.", { a: 'mesurer', n: 3 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ],
    oscilloscope_tension: [
      ["Poser le matériel", "Touche « Oscilloscope » puis « Alimentation continue » pour les poser.", { a: 'placer_materiel', n: 2 }],
      ["Fixer la référence", "Fais glisser « Commutateur » pour choisir GND : la trace se place sur la ligne de référence.", { a: 'choisir_couplage' }],
      ["Régler la sensibilité", "Fais glisser « Sensibilité » pour obtenir la plus petite valeur qui garde la trace visible.", { a: 'regler_sensibilite' }],
      ["Mesurer la tension continue", "Remets le commutateur sur DC, lis la déviation en divisions sur l'écran et note-la dans le cahier.", { a: 'mesurer', n: 1 }],
      ["Passer au GBF", "Touche « GBF » pour le poser à la place de l'alimentation.", { a: 'regler_gbf' }],
      ["Régler la base de temps", "Fais glisser « Base de temps » jusqu'à voir une période bien lisible.", { a: 'regler_base_temps' }],
      ["Mesurer la tension variable", "Compte les divisions d'une période et lis la valeur maximale, puis note-les.", { a: 'mesurer', n: 4 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ],
    osmose_pomme_de_terre: [
      ['Poser le matériel', 'Touche un par un les points verts « Pomme de terre », « Couteau » et « Règle » : ils se posent sur la paillasse.', { a: 'placer_materiel', n: 3 }],
      ['Remplir les tubes', 'Appuie sur un tube sans lâcher, glisse-le vers un des 4 grands flacons du fond (eau distillée, puis sucre 125, 250 et 375 g/L), puis lâche. Un tube par flacon.', { a: 'placer_materiel', n: 7 }],
      ['Mesurer une tranche neuve', 'Dans « Règle », choisis « Tranche neuve », lis sa longueur sur la règle graduée, puis note-la dans le cahier.', { a: 'mesurer', n: 1 }],
      ['Introduire les tranches', 'Touche « Tranches » au-dessus de chaque tube : 4 tranches entrent dans le tube.', { a: 'introduire_tranches', n: 4 }],
      ['Laisser agir 2 heures', 'Dans « Laisser passer le temps », touche « +2 h », puis sors les tranches avec « Règle » et le choix du tube.', { a: 'mesurer', n: 2 }],
      ['Mesurer chaque tube', 'Pour chaque tube, lis la longueur moyenne des tranches sur la règle et note-la dans le cahier.', { a: 'mesurer', n: 5 }],
      ['Conclure', 'Ouvre le bilan, puis réponds au quiz.', { fin: true }]
    ],
    sol_constituants: [
      ["Préparer le bocal", "Touche « Bocal », « Terre » puis « Eau » : le bocal se remplit.", { a: 'placer_materiel', n: 2 }],
      ["Secouer", "Fais monter et descendre le doigt sur « Secouer le bocal » pendant 3 minutes.", { a: 'agiter' }],
      ["Décanter et secouer encore", "Appuie sur « +30 min » pour laisser décanter, puis secoue une seconde fois.", { a: 'agiter', n: 2 }],
      ["Laisser reposer", "Appuie sur « +24 h » pour laisser les couches se former.", { a: 'mesurer', n: 1 }],
      ["Mesurer les couches", "Touche « Règle graduée » et mesure la hauteur de chaque couche et celle de la terre totale.", { a: 'mesurer', n: 4 }],
      ["Calculer les pourcentages", "Calcule la part de chaque couche dans le cahier.", { a: 'mesurer', n: 7 }],
      ["Conclure", "Ouvre le bilan, puis réponds au quiz.", { fin: true }]
    ]
  };

  // Quiz : une seule bonne réponse par question, explication affichée après le choix.
  var QUIZ = {
    focale_lentille: [
      { q: 'Pour obtenir sur un écran une image réelle d\'un objet avec une lentille convergente, où faut-il placer l\'objet ?',
        o: ['Entre la lentille et son foyer', 'Au-delà de la distance focale f\'', 'Collé contre la lentille'], c: 1,
        e: 'Si l\'objet est plus loin que f\', les rayons convergent après la lentille : l\'image est réelle et peut être reçue sur un écran. Entre la lentille et le foyer, les rayons divergent et aucune image ne se forme sur l\'écran.' },
      { q: 'En autocollimation (miroir plan derrière la lentille), l\'image nette se forme dans le plan de l\'objet. Que représente alors la distance entre l\'objet et la lentille ?',
        o: ['La distance focale f\'', 'Le double de f\'', 'La distance entre la lentille et le miroir'], c: 0,
        e: 'L\'objet est au foyer : les rayons sortent parallèles, le miroir les renvoie, et la lentille les refait converger au foyer, donc sur l\'objet lui-même. La distance objet-lentille est f\'.' },
      { q: 'Dans la méthode de Bessel, quelle condition doit vérifier la distance D entre l\'objet et l\'écran ?',
        o: ['D inférieure à 4f\'', 'D égale à f\'', 'D supérieure à 4f\''], c: 2,
        e: 'Deux positions de la lentille donnent une image nette seulement si D > 4f\'. Pour D = 4f\' il n\'y en a qu\'une, et pour D < 4f\' aucune.' },
      { q: 'Dans la relation de conjugaison, pourquoi la distance algébrique OA est-elle négative ?',
        o: ['Parce que l\'objet est placé avant la lentille, dans le sens inverse de la lumière', 'Parce qu\'une distance ne peut pas être positive', 'Parce que l\'objet est plus petit que l\'image'], c: 0,
        e: 'On oriente l\'axe dans le sens de propagation de la lumière. L\'objet étant avant la lentille, sa position par rapport au centre O est négative.' },
      { q: 'Comment réduire l\'incertitude sur la valeur de f\' obtenue ?',
        o: ['Garder une seule mesure bien faite', 'Répéter les essais et calculer la moyenne', 'Choisir la valeur qui paraît la plus proche du résultat attendu'], c: 1,
        e: 'Chaque lecture comporte une petite erreur (netteté jugée à l\'oeil, parallaxe). Répéter les essais et faire la moyenne réduit l\'effet de ces erreurs aléatoires.' }
    ],
    titrage_acide_base: [
      { q: 'Pourquoi faut-il mettre des lunettes avant de manipuler la solution de soude ?',
        o: ['Pour mieux lire la burette', 'Parce que la soude est corrosive et peut causer des lésions graves à l\'oeil', 'Parce que la lumière du laboratoire est trop forte'], c: 1,
        e: 'L\'hydroxyde de sodium est corrosif. Une projection dans l\'oeil peut provoquer des lésions graves : la protection se met avant de commencer.' },
      { q: 'Pourquoi chasse-t-on la bulle d\'air située sous le robinet de la burette ?',
        o: ['Parce qu\'elle colore la solution', 'Parce qu\'elle laisse sortir moins de liquide que le volume lu, ce qui fausse Ve', 'Parce qu\'elle bouche définitivement le robinet'], c: 1,
        e: 'Pendant le dosage la bulle se remplit : une partie du volume lu n\'est pas du liquide versé. Le volume équivalent mesuré est alors trop grand.' },
      { q: 'Pourquoi verse-t-on goutte à goutte près de l\'équivalence ?',
        o: ['Pour économiser la soude', 'Parce qu\'une seule goutte peut changer le pH de plusieurs unités', 'Parce que la burette se vide plus vite'], c: 1,
        e: 'Autour de l\'équivalence le pH varie très vite. Verser trop vite fait dépasser le virage et le volume lu est trop grand.' },
      { q: 'À l\'équivalence, quelle relation relie les quantités de matière ?',
        o: ['Ca x Va = Cb x Ve', 'Ca + Va = Cb + Ve', 'Ca / Cb = Ve x Va'], c: 0,
        e: 'À l\'équivalence l\'acide et la base ont été mélangés dans les proportions de la réaction : la quantité d\'acide initiale, Ca x Va, est égale à la quantité de base versée, Cb x Ve (réaction 1 pour 1).' },
      { q: 'Où lit-on le volume sur la burette ?',
        o: ['Au sommet du liquide, de loin', 'Au bas du ménisque, l\'oeil à la hauteur du trait', 'À la goutte qui tombe'], c: 1,
        e: 'On lit le bas du ménisque avec l\'oeil au niveau du trait. De haut ou de bas, la parallaxe décale la lecture.' }
    ],
    lois_courant: [
      { q: "Dans un circuit en série, comment varie l'intensité du courant d'un point à un autre ?",
        o: ["Elle diminue après chaque résistor", "Elle a la même valeur en tout point", "Elle augmente près du générateur"], c: 1,
        e: "Dans une boucle sans ramification le courant ne s'accumule nulle part : c'est la loi d'unicité de l'intensité en série." },
      { q: "Comment branche-t-on un ampèremètre ?",
        o: ["En série, dans le fil du circuit", "En dérivation, aux bornes d'un dipôle", "Directement aux bornes du générateur"], c: 0,
        e: "L'ampèremètre mesure le courant qui le traverse : il doit être dans le fil. En dérivation aux bornes d'un dipôle, il court-circuiterait ce dipôle." },
      { q: "Que dit la loi des noeuds pour un circuit en dérivation ?",
        o: ["Le courant dans la branche principale est égal à la somme des courants des branches", "Le courant est le même dans toutes les branches", "Le courant de la branche principale est la différence des courants des branches"], c: 0,
        e: "Le courant qui arrive au noeud se répartit dans les branches : I0 = I1 + I2." },
      { q: "Pourquoi commence-t-on par le plus grand calibre ?",
        o: ["Pour avoir la lecture la plus précise", "Pour protéger l'appareil si le courant est plus fort que prévu", "Pour que l'aiguille bouge plus vite"], c: 1,
        e: "Un courant trop fort sur un petit calibre peut abîmer l'appareil. On diminue ensuite le calibre pour une lecture plus précise." },
      { q: "Pourquoi ouvre-t-on K avant de déplacer l'ampèremètre ?",
        o: ["Pour modifier le montage sans courant dans le circuit", "Pour économiser le générateur", "Parce que l'ampèremètre ne marche que K ouvert"], c: 0,
        e: "On modifie un montage seulement hors tension, pour éviter un mauvais branchement sous courant." }
    ],
    lois_tensions: [
      { q: "En série, quelle relation lie la tension du générateur et les tensions des deux résistors ?",
        o: ["La tension du générateur est égale à la somme des deux tensions", "La tension du générateur est égale à chacune des deux tensions", "La tension du générateur est la différence des deux tensions"], c: 0,
        e: "C'est la loi d'additivité des tensions : U_PN = U_PA + U_AN." },
      { q: "En dérivation, comment se comparent les tensions aux bornes des branches et du générateur ?",
        o: ["Elles sont égales", "Elles s'additionnent", "Elles sont proportionnelles aux résistances"], c: 0,
        e: "Les branches sont reliées aux mêmes deux points : c'est la loi d'unicité de la tension en dérivation." },
      { q: "Comment branche-t-on un voltmètre ?",
        o: ["En série dans le circuit", "En dérivation, aux bornes du dipôle", "Entre le générateur et l'interrupteur uniquement"], c: 1,
        e: "Le voltmètre mesure la différence entre deux points : il se branche en dérivation aux bornes du dipôle étudié." },
      { q: "Pourquoi la somme mesurée peut-elle différer légèrement de la valeur du générateur ?",
        o: ["Parce que la loi est fausse", "À cause des incertitudes de lecture et de l'appareil", "Parce que le courant est trop faible"], c: 1,
        e: "Chaque mesure a une incertitude : un petit écart est normal et ne remet pas la loi en cause." },
      { q: "En dérivation, que devient la tension aux bornes de R1 si on retire R2 ?",
        o: ["Elle reste la même", "Elle double", "Elle devient nulle"], c: 0,
        e: "R1 reste reliée aux mêmes bornes du générateur : sa tension ne change pas." }
    ],
    mesure_intensite: [
      { q: "Quel calibre choisit-on pour la lecture finale ?",
        o: ["Le plus grand calibre", "Le plus petit calibre pour lequel l'aiguille reste sur l'échelle", "N'importe lequel"], c: 1,
        e: "Plus le calibre est petit, plus la lecture est précise, tant que l'aiguille ne sort pas de l'échelle." },
      { q: "Comment calcule-t-on l'intensité à partir du cadran ?",
        o: ["I = C x lecture / nombre total de divisions", "I = C + lecture", "I = lecture / C"], c: 0,
        e: "L'intensité est proportionnelle à la lecture : I = C x l / D, avec C le calibre, l la lecture et D le nombre de divisions." },
      { q: "Où place-t-on l'ampèremètre ?",
        o: ["En série, dans le fil du circuit", "En dérivation aux bornes de R1", "Aux bornes du générateur"], c: 0,
        e: "Il doit être traversé par le courant à mesurer." },
      { q: "Que représente l'incertitude relative ?",
        o: ["Le rapport entre l'incertitude absolue et la valeur mesurée", "La différence entre deux mesures", "La valeur du calibre"], c: 0,
        e: "Elle compare l'incertitude à la grandeur mesurée et donne la précision de la mesure." },
      { q: "Pourquoi commence-t-on par le plus grand calibre ?",
        o: ["Pour protéger l'appareil", "Pour mesurer plus vite", "Pour que K reste ouvert"], c: 0,
        e: "Si le courant est plus fort que le calibre, l'appareil risque d'être endommagé." }
    ],
    mesure_tension_masse: [
      { q: "Comment branche-t-on un voltmètre pour mesurer la tension d'un résistor ?",
        o: ["En série avec lui", "En dérivation à ses bornes", "Entre la masse et le générateur seulement"], c: 1,
        e: "La tension est une différence entre deux points : on relie le voltmètre aux deux bornes du dipôle." },
      { q: "Que se passe-t-il à l'affichage quand on inverse les branchements d'un multimètre ?",
        o: ["Le signe de la valeur change", "La valeur double", "Rien ne change"], c: 0,
        e: "Échanger les bornes inverse le signe de la tension affichée." },
      { q: "Que représente la masse dans un circuit ?",
        o: ["Le point dont le potentiel sert de référence, pris égal à 0 V", "Le point où la tension est maximale", "Le fil le plus long"], c: 0,
        e: "On choisit un point de référence et on mesure les potentiels par rapport à lui." },
      { q: "Quelle relation relie les potentiels de P et de A à la tension U_PA ?",
        o: ["U_PA = V_P - V_A", "U_PA = V_P + V_A", "U_PA = V_A - V_P"], c: 0,
        e: "Une tension est une différence de potentiels : U_PA = V_P - V_A." },
      { q: "Quelle est la tension aux bornes de l'interrupteur ouvert dans ce circuit en série ?",
        o: ["Elle est nulle", "Elle est égale à celle du générateur", "Elle est égale à celle de R1"], c: 1,
        e: "Interrupteur ouvert, aucun courant ne passe : les résistors n'ont pas de tension, et toute la tension du générateur apparaît aux bornes de K." }
    ],
    migration_ions: [
      { q: "Vers quelle électrode se déplacent les ions cuivre Cu2+ (bleus) ?",
        o: ["Vers l'électrode reliée à la borne négative", "Vers l'électrode reliée à la borne positive", "Ils ne se déplacent pas"], c: 0,
        e: "Les ions positifs sont attirés par la borne négative." },
      { q: "Vers quelle électrode se déplacent les ions permanganate MnO4- (violets) ?",
        o: ["Vers la borne négative", "Vers la borne positive", "Vers le milieu du papier"], c: 1,
        e: "Les ions négatifs sont attirés par la borne positive." },
      { q: "Quels sont les porteurs de charge dans un électrolyte ?",
        o: ["Seulement des électrons", "Des ions positifs et des ions négatifs", "Seulement des ions positifs"], c: 1,
        e: "Dans une solution, le courant est dû au déplacement d'ions des deux signes, alors que dans un métal ce sont des électrons." },
      { q: "Que montre le sens de déplacement des ions positifs ?",
        o: ["Il est le même que le sens conventionnel du courant", "Il est opposé au sens conventionnel du courant", "Il n'a aucun rapport avec le courant"], c: 0,
        e: "Le sens conventionnel du courant est celui du déplacement des charges positives." },
      { q: "Pourquoi ne faut-il pas déplacer le montage pendant le passage du courant ?",
        o: ["Parce que le déplacement perturberait le dépôt et fausserait l'observation", "Parce que le générateur chauffe", "Parce que les cristaux s'arrêteraient de fondre"], c: 0,
        e: "Les taches colorées se déplacent lentement : une secousse brouille l'observation." }
    ],
    oscilloscope_tension: [
      { q: "Pourquoi place-t-on d'abord le commutateur sur GND ?",
        o: ["Pour fixer la ligne de référence, où la tension vaut 0", "Pour augmenter la sensibilité", "Pour mesurer la fréquence"], c: 0,
        e: "GND met l'entrée à zéro : on repère la position de la trace pour u = 0." },
      { q: "Comment calcule-t-on une tension continue lue sur l'écran ?",
        o: ["U = Sv x y", "U = Sb x y", "U = y / Sv"], c: 0,
        e: "La tension est la déviation y, en divisions, multipliée par la sensibilité verticale Sv." },
      { q: "Comment obtient-on la période et la fréquence ?",
        o: ["T = n x Sb et f = 1 / T", "T = n / Sb et f = T", "T = Sv x n et f = 1 / Sv"], c: 0,
        e: "La période est le nombre de divisions n multiplié par la base de temps Sb ; la fréquence est l'inverse de la période." },
      { q: "Pour une tension sinusoïdale, quelle relation lie la valeur efficace et la valeur maximale ?",
        o: ["Ueff = Um / racine de 2", "Ueff = Um x 2", "Ueff = Um"], c: 0,
        e: "Pour une sinusoïde, Ueff = Um / racine de 2, ce que mesure un multimètre en position alternative." },
      { q: "Pourquoi choisit-on la plus petite sensibilité qui garde la trace visible ?",
        o: ["Pour que la lecture soit plus précise", "Pour que la trace aille plus vite", "Pour protéger l'appareil"], c: 0,
        e: "Plus la sensibilité est petite, plus la déviation est grande et moins la lecture est incertaine." }
    ],
    osmose_pomme_de_terre: [
      { q: "Que devient une tranche de pomme de terre placée dans l'eau distillée ?",
        o: ["Elle absorbe de l'eau et s'allonge", "Elle perd de l'eau et raccourcit", "Elle ne change pas"], c: 0,
        e: "Le milieu extérieur est moins concentré que les cellules : l'eau y entre." },
      { q: "Que devient une tranche dans une solution très concentrée de saccharose ?",
        o: ["Elle gonfle", "Elle perd de l'eau et raccourcit", "Elle devient plus sucrée sans changer de taille"], c: 1,
        e: "Le milieu est plus concentré que les cellules : l'eau en sort." },
      { q: "Pourquoi utilise-t-on des tranches de mesures identiques ?",
        o: ["Pour que les différences viennent des solutions et pas des tranches", "Pour aller plus vite", "Pour avoir une longueur nulle"], c: 0,
        e: "On ne change qu'un facteur à la fois pour pouvoir comparer." },
      { q: "Dans quel sens l'eau se déplace-t-elle par osmose ?",
        o: ["Du milieu le moins concentré vers le plus concentré", "Du milieu le plus concentré vers le moins concentré", "Elle ne se déplace pas"], c: 0,
        e: "À travers la membrane, l'eau va vers la solution la plus concentrée." },
      { q: "Pourquoi attend-on environ 2 heures avant la mesure finale ?",
        o: ["Parce que les échanges d'eau sont lents", "Parce que la solution doit refroidir", "Parce que les tranches doivent sécher"], c: 0,
        e: "Mesurer trop tôt donne des longueurs presque inchangées." }
    ],
    sol_constituants: [
      { q: "Dans le bocal, dans quel ordre se déposent les couches, du fond vers le haut ?",
        o: ["Sable, limon, argile", "Argile, limon, sable", "Limon, sable, argile"], c: 0,
        e: "Les grains les plus gros tombent les premiers : sable, puis limon, puis argile." },
      { q: "Pourquoi secoue-t-on le bocal pendant 3 minutes ?",
        o: ["Pour mettre toutes les particules en suspension dans l'eau", "Pour chauffer la terre", "Pour dissoudre le sable"], c: 0,
        e: "Les particules se séparent et se déposent ensuite selon leur taille." },
      { q: "Comment calcule-t-on le pourcentage d'une couche ?",
        o: ["Hauteur de la couche / hauteur de la terre totale x 100", "Hauteur de la couche x hauteur totale", "Hauteur totale / hauteur de la couche"], c: 0,
        e: "Le pourcentage compare la couche à l'ensemble de la terre." },
      { q: "Pourquoi laisser reposer 24 heures ou plus ?",
        o: ["L'argile est très fine et se dépose lentement", "Pour que l'eau s'évapore", "Pour que le sable se dissolve"], c: 0,
        e: "Tant que l'eau reste trouble, l'argile n'est pas totalement déposée." },
      { q: "À quoi sert le diagramme triangulaire ?",
        o: ["À repérer le type de sol à partir des pourcentages de sable, limon et argile", "À mesurer la hauteur des couches", "À calculer la profondeur du prélèvement"], c: 0,
        e: "Les trois pourcentages donnent un point du triangle qui désigne la texture du sol." }
    ]
  };

  // Repères mis en avant à chaque étape (les autres restent de simples points, sans nom).
  var CIBLES = {
    lois_courant: { 1: ['Alimentation', 'Tension'], 2: ['Interrupteur', 'Résistance', 'Fils'], 3: ['Ampèremètre', 'Interrupteur', 'Calibre'], 4: ['Résistance', 'Interrupteur'], 5: ['Ampèremètre', 'Interrupteur', 'Calibre'], 6: [] },
    lois_tensions: { 1: ['Alimentation', 'Tension'], 2: ['Résistance', 'Interrupteur', 'Fils'], 3: ['Interrupteur'], 4: ['Voltmètre', 'Calibre'], 5: ['Résistance', 'Voltmètre', 'Interrupteur', 'Calibre'], 6: [] },
    mesure_intensite: { 1: ['Alimentation', 'Tension'], 2: ['Ampèremètre', 'Résistance', 'Interrupteur', 'Fils'], 3: ['Calibre'], 4: ['Interrupteur', 'Ampèremètre', 'Calibre'], 5: ['Multimètre', 'Calibre'], 6: [] },
    mesure_tension_masse: { 1: ['Alimentation', 'Tension', 'Résistance', 'Interrupteur', 'Fils'], 2: ['Voltmètre', 'Multimètre', 'Calibre'], 3: ['Voltmètre', 'Multimètre', 'Interrupteur', 'Calibre'], 4: ['Inverser'], 5: ['COM'], 6: ['Voltmètre', 'Multimètre', 'Calibre'], 7: [] },
    migration_ions: { 1: ['Gants', 'Papier-filtre'], 2: ['Spatule', 'Cristal'], 3: ['Fils', 'Électrode', 'Alimentation', 'Rhéostat', 'Ampèremètre'], 4: ['Interrupteur'], 5: [], 6: [], 7: [] },
    oscilloscope_tension: { 1: ['Oscilloscope', 'Alimentation continue', 'Fils'], 2: ['Commutateur'], 3: ['Sensibilité'], 4: ['Commutateur'], 5: ['GBF', 'Fils'], 6: ['Base de temps', 'Sensibilité'], 7: ['Base de temps', 'Sensibilité'], 8: [] },
    osmose_pomme_de_terre: { 1: ['Pomme de terre', 'Couteau', 'Règle'], 2: ['Tube'], 3: ['Règle'], 4: ['Tranches'], 5: ['Règle', 'Tube'], 6: ['Règle'], 7: [] },
    sol_constituants: { 1: ['Bocal', 'Terre', 'Eau'], 2: ['Secouer'], 3: ['Secouer'], 4: [], 5: ['Règle'], 6: [], 7: [] },
    titrage_acide_base: {
      1: ['Lunettes', 'Molette de la pince'],
      2: ['Robinet', 'Bécher de soude'],
      3: ['Pipette jaugée', 'Valve A', 'Valve S', 'Valve E', 'Erlenmeyer'],
      4: ['Compte-gouttes', 'Erlenmeyer'],
      5: ['Erlenmeyer', 'Robinet'],
      6: ['Robinet', 'Agiter'],
      7: ['Robinet'],
      8: ['Pissette', 'Erlenmeyer'],
      9: ['Pissette', 'Erlenmeyer', 'Robinet']
    }
  };
  function marquer(cur) {
    var def = CIBLES[labCourant], noms = def && def[cur]; if (!def) return;
    Array.prototype.forEach.call(document.querySelectorAll('.tag-g'), function (t) {
      var x = t.textContent || '', ok = !noms || noms.some(function (n) { return x.indexOf(n) === 0; });
      if (ok) t.setAttribute('data-cible', '1'); else t.removeAttribute('data-cible');
    });
    document.body.setAttribute('data-cibles', '1');
  }
  var minuteur = null, labCourant = null, termine = false, fait = {}, courant = null, rappels = [];

  function el(t, a, k) {
    var n = document.createElement(t);
    Object.keys(a || {}).forEach(function (x) { if (x === 'texte') n.textContent = a[x]; else n.setAttribute(x, a[x]); });
    (k || []).forEach(function (c) { n.appendChild(c); });
    return n;
  }
  function $(s) { return document.querySelector(s); }

  // Étape courante (1 à n) selon l'état réel de la simulation.
  function etapeBanc(ctx) {
    var b = ctx.banc(); if (!b || !b.modele) return 1;
    var S = b.modele.etat, p = S.placed;
    if (!(p.banc && p.regle && p.source && p.objet && p.lentille)) return 1;
    if (!S.allume) return 2;
    var img = S.image;
    if (!(p.ecran || p.miroir) || !(img && img.nette)) { if (!fait.nette) return 3; }
    fait.nette = true;
    var cases = document.querySelectorAll('#commandes .bt input'), n = 0;
    Array.prototype.forEach.call(cases, function (i) { if (i.value) n++; });
    if (n < 3) return 4;
    var m = false;
    Array.prototype.forEach.call(document.querySelectorAll('#commandes .ligne > label + input'), function (i) { if (i.value) m = true; });
    if (!m) return 5;
    return termine ? 7 : 6;
  }
  function etapeJournal(ctx) {
    var liste = PARCOURS[labCourant], j = (ctx.journal && ctx.journal()) || [], n = {}, ok = [], i, k;
    j.forEach(function (e) { if (e && e.action) n[e.action] = (n[e.action] || 0) + 1; });
    for (i = 0; i < liste.length; i++) { var sp = liste[i][2] || {}; ok.push(sp.fin ? termine : (n[sp.a] || 0) >= (sp.n || 1)); }
    for (i = 0; i < liste.length; i++) { if ((liste[i][2] || {}).fin) return i + 1; var fait2 = false; for (k = i; k < liste.length; k++) if (ok[k] && !(liste[k][2] || {}).fin) fait2 = true; if (!fait2) return i + 1; }
    return liste.length;
  }
  function etapeDosage() {
    var m = /(\d+)\s*\/\s*9/.exec(($('#badge') || {}).textContent || ''); return m ? parseInt(m[1], 10) : 1;
  }

  function dessiner(ctx) {
    var z = $('#parcours'), liste = PARCOURS[labCourant]; if (!z || !liste) return;
    var cur = labCourant === 'focale_lentille' ? etapeBanc(ctx) : labCourant === 'titrage_acide_base' ? etapeDosage() : etapeJournal(ctx), cle = cur + '|' + termine; marquer(cur);
    courant = { index: Math.min(cur, liste.length), total: liste.length, titre: liste[Math.min(cur, liste.length) - 1][0], faites: liste.slice(0, Math.max(0, cur - 1)).map(function (e) { return e[0]; }) };
    if (z.getAttribute('data-cle') === cle) return; z.setAttribute('data-cle', cle);
    var cz = $('#consigne'); if (cz) { cz.hidden = false; cz.textContent = 'À faire : ' + liste[Math.min(cur, liste.length) - 1][1]; }
    rappels.forEach(function (f) { try { f(courant); } catch (_) { } });
    while (z.firstChild) z.removeChild(z.firstChild);
    z.appendChild(el('div', { 'class': 'carte-tete' }, [el('h2', { texte: 'Parcours de la séance' }), el('span', { 'class': 'badge', texte: Math.min(cur, liste.length) + ' / ' + liste.length }), (function () { var b = el('button', { type: 'button', 'class': 'aide', texte: 'Aide' }); b.addEventListener('click', function () { guide(labCourant, true); }); return b; }())]));
    var ol = el('ol', { 'class': 'etapes' });
    liste.forEach(function (e, i) {
      var etat = i + 1 < cur ? 'fait' : i + 1 === cur ? 'now' : '';
      ol.appendChild(el('li', { 'class': etat }, [el('span', { 'class': 'pt', texte: etat === 'fait' ? 'OK' : String(i + 1) }), el('div', {}, [el('b', { texte: e[0] }), etat === 'now' ? el('div', { 'class': 'petit', texte: e[1] }) : el('span')])]));
    });
    z.appendChild(ol);
  }

  function demarrer(id, ctx) {
    arreter(); labCourant = id; termine = false; fait = {}; rappels = [];
    var z = $('#parcours'); if (!z) return;
    if (!PARCOURS[id]) { z.hidden = true; return; }
    z.hidden = false; z.removeAttribute('data-cle'); guide(id, false);
    dessiner(ctx); minuteur = setInterval(function () { dessiner(ctx); }, 500);
  }
  function arreter() {
    if (minuteur) { clearInterval(minuteur); minuteur = null; }
    var gd = $('#guide'); if (gd && gd.parentNode) gd.parentNode.removeChild(gd); var z = $('#parcours'); if (z) z.hidden = true; var cz = $('#consigne'); if (cz) cz.hidden = true; document.body.removeAttribute('data-cibles'); labCourant = null;
  }


  // Guide de première utilisation : affiché une fois par simulation, rouvrable avec « Aide ».
  function guide(id, force) {
    var cle = 'edulab_guide_' + id, vu = false;
    try { vu = window.localStorage.getItem(cle) === '1'; } catch (_) { }
    if (vu && !force) return;
    var ancien = $('#guide'); if (ancien) ancien.parentNode.removeChild(ancien);
    var liste = PARCOURS[id], titre = ($('#titre') && $('#titre').textContent) || '';
    var pts = [
      ['Suis la consigne', 'La bande verte « À faire » au-dessus de la scène te dit quoi faire. Elle change à chaque étape.'],
      ['Utilise les points verts', 'Chaque point nommé est un objet ou un réglage. Touche-le, ou appuie dessus et glisse-le jusqu\'à l\'emplacement proposé, puis relâche.'],
      ['Regarde de près', 'Fais tourner la scène avec un doigt et zoome avec deux doigts. Les boutons sous la scène changent la vue.'],
      ['Note et termine', 'Écris tes mesures dans le cahier. À la fin, touche « Terminer » pour voir le bilan, puis réponds au quiz.']
    ];
    var corps = el('div', { 'class': 'guide-corps' }, [el('h2', { texte: 'Comment faire cette séance' })]);
    if (titre) corps.appendChild(el('p', { 'class': 'petit', texte: titre + (liste ? ' : ' + liste.length + ' étapes.' : '') }));
    var ol = el('ol', { 'class': 'guide-liste' });
    pts.forEach(function (p, i) { ol.appendChild(el('li', {}, [el('span', { 'class': 'pt', texte: String(i + 1) }), el('div', {}, [el('b', { texte: p[0] }), el('div', { 'class': 'petit', texte: p[1] })])])); });
    corps.appendChild(ol);
    var ok = el('button', { type: 'button', 'class': 'prim', texte: 'J\'ai compris, commencer' });
    corps.appendChild(ok);
    var fond = el('div', { id: 'guide', 'class': 'guide', role: 'dialog', 'aria-modal': 'true' }, [corps]);
    ok.addEventListener('click', function () { try { window.localStorage.setItem(cle, '1'); } catch (_) { } if (fond.parentNode) fond.parentNode.removeChild(fond); });
    document.body.appendChild(fond);
  }

  // Quiz : ajouté sous le bilan. Si l'assistant IA est connecté, l'élève peut demander un quiz
  // construit d'après sa séance ; sinon (ou en cas d'échec) le quiz standard est proposé.
  function quiz(id, zone) {
    var std = QUIZ[id]; termine = true;
    zone.appendChild(el('h3', { texte: 'Quiz' }));
    var boite = el('div', { 'class': 'quiz' }); zone.appendChild(boite);
    function confirmer(message, siOui, siNon) {
      while (boite.firstChild) boite.removeChild(boite.firstChild);
      boite.appendChild(el('p', { texte: message }));
      var btnOui = el('button', { type: 'button', 'class': 'prim', texte: 'Oui, je confirme' });
      var btnNon = el('button', { type: 'button', 'class': 'sec', texte: 'Non, annuler' });
      btnOui.addEventListener('click', siOui);
      btnNon.addEventListener('click', siNon);
      var btns = el('div', { style: 'display: flex; gap: 8px; margin-top: 12px;' });
      btns.appendChild(btnOui); btns.appendChild(btnNon);
      boite.appendChild(btns);
    }
    function lancer(qs, perso) {
      var i = 0, bon = 0;
      var etatSauve = null;
      function sauverEtat() {
        etatSauve = boite.cloneNode(true);
      }
      function restaurerEtat() {
        while (boite.firstChild) boite.removeChild(boite.firstChild);
        if (etatSauve) {
          while (etatSauve.firstChild) {
            boite.appendChild(etatSauve.firstChild);
          }
        }
      }
      function question() {
        while (boite.firstChild) boite.removeChild(boite.firstChild);
        if (i >= qs.length) {
          boite.appendChild(el('div', { 'class': 'score' }, [el('b', { texte: bon + ' / ' + qs.length }), el('div', {}, [el('b', { texte: 'Résultat du quiz' }), el('div', { 'class': 'petit', texte: 'Relis les explications des questions manquées.' })])]));
          var btnCompteRendu = el('button', { type: 'button', 'class': 'prim', texte: 'Voir mon compte rendu' });
          btnCompteRendu.addEventListener('click', function () {
            if (window.EduLabDemo && window.EduLabDemo.quizTermine) {
              window.EduLabDemo.quizTermine();
            }
          });
          boite.appendChild(btnCompteRendu);
          return;
        }
        var Q = qs[i], retour = el('div'), fini = false;
        boite.appendChild(el('p', { 'class': 'petit', texte: (perso ? 'Quiz sur ta séance · ' : '') + 'Question ' + (i + 1) + ' sur ' + qs.length }));
        boite.appendChild(el('p', { texte: Q.q, 'class': 'q' }));
        var liste = el('div', { 'class': 'choix' });
        Q.o.forEach(function (t, k) {
          var b = el('button', { type: 'button', 'class': 'btn choix-b', texte: t });
          b.addEventListener('click', function () {
            if (fini) return; fini = true; var ok = k === Q.c; if (ok) bon++;
            Array.prototype.forEach.call(liste.children, function (x, j) { x.disabled = true; if (j === Q.c) x.className = 'btn choix-b juste'; else if (j === k) x.className = 'btn choix-b faux'; });
            retour.appendChild(el('div', { 'class': 'item' + (ok ? '' : ' err') }, [el('b', { texte: ok ? 'Réponse correcte' : 'Réponse incorrecte' }), el('div', { 'class': 'petit', texte: Q.e })]));
            var s2 = el('button', { type: 'button', 'class': 'prim', texte: i + 1 < qs.length ? 'Question suivante' : 'Voir le résultat' });
            s2.addEventListener('click', function () { i++; question(); }); retour.appendChild(s2);
          });
          liste.appendChild(b);
        });
        boite.appendChild(liste); boite.appendChild(retour);
        var passer = el('button', { type: 'button', 'class': 'sec', texte: 'Passer le quiz', style: 'margin-top: 16px;' });
        passer.addEventListener('click', function () {
          sauverEtat();
          confirmer('Es-tu sûr de vouloir terminer sans finir le quiz ?', function () {
            if (window.EduLabDemo && window.EduLabDemo.quizTermine) {
              window.EduLabDemo.quizTermine();
            }
          }, restaurerEtat);
        });
        boite.appendChild(passer);
      }
      question();
    }
    function choix(message) {
      while (boite.firstChild) boite.removeChild(boite.firstChild);
      if (message) boite.appendChild(el('p', { 'class': 'petit', texte: message }));
      if (window.AssistantIA && AssistantIA.pret()) {
        var b = el('button', { type: 'button', 'class': 'prim', texte: 'Quiz sur ma séance (assistant IA)' });
        b.addEventListener('click', function () {
          while (boite.firstChild) boite.removeChild(boite.firstChild);
          var annule = false;
          var chargement = el('p', { 'class': 'petit', texte: 'L\'assistant prépare des questions d\'après ce que tu as fait...' });
          boite.appendChild(chargement);
          var passer = el('button', { type: 'button', 'class': 'sec', texte: 'Passer au quiz standard', style: 'margin-top: 12px;' });
          passer.addEventListener('click', function () {
            annule = true;
            choix('Tu peux faire le quiz standard.');
          });
          boite.appendChild(passer);
          var timeoutId = setTimeout(function () {
            chargement.textContent = 'L\'assistant prend du temps (le service peut avoir été en veille). Attends encore ou passe au quiz standard.';
          }, 70000);
          AssistantIA.genererQuiz(function (qs, err) {
            clearTimeout(timeoutId);
            if (annule) return;
            if (qs) {
              lancer(qs, true);
            } else {
              var msgErreur = err === 'indisponible' ? 'L\'assistant n\'est pas disponible pour le moment.'
                : err === 'erreur' ? 'L\'assistant n\'a pas pu générer de quiz.'
                : err === 'invalide' ? 'L\'assistant a généré un quiz invalide.'
                : 'Le quiz personnalisé n\'est pas disponible pour le moment.';
              choix(msgErreur + ' Tu peux faire le quiz standard.');
            }
          });
        });
        boite.appendChild(b);
      }
      var c = el('button', { type: 'button', 'class': window.AssistantIA && AssistantIA.pret() ? 'sec' : 'prim', texte: 'Quiz standard (5 questions)' });
      c.addEventListener('click', function () { lancer(std, false); }); boite.appendChild(c);
      var passer = el('button', { type: 'button', 'class': 'sec', texte: 'Terminer sans quiz', style: 'margin-top: 12px;' });
      passer.addEventListener('click', function () {
        var etatChoix = boite.cloneNode(true);
        confirmer('Es-tu sûr de vouloir terminer sans faire de quiz ?', function () {
          if (window.EduLabDemo && window.EduLabDemo.quizTermine) {
            window.EduLabDemo.quizTermine();
          }
        }, function () {
          while (boite.firstChild) boite.removeChild(boite.firstChild);
          while (etatChoix.firstChild) boite.appendChild(etatChoix.firstChild);
        });
      });
      boite.appendChild(passer);
    }
    if (!std) {
      boite.appendChild(el('p', { 'class': 'petit', texte: 'Aucun quiz n\'est disponible pour cette expérience.' }));
      var continuer = el('button', { type: 'button', 'class': 'prim', texte: 'Terminer' });
      continuer.addEventListener('click', function () {
        if (window.EduLabDemo && window.EduLabDemo.quizTermine) {
          window.EduLabDemo.quizTermine();
        }
      });
      boite.appendChild(continuer);
      return;
    }
    choix('');
  }

  window.Seance = { etape: function () { return courant; }, surChangement: function (f) { rappels.push(f); }, demarrer: demarrer, arreter: arreter, quiz: quiz, PARCOURS: PARCOURS, QUIZ: QUIZ };
}());
