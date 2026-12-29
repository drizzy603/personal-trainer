// Another exercise for this one (web 20261229-4): what works the same muscles comes first, wherever a lift is swapped. The library
// has 264; the swap lists began with the first ten of it, or with the alphabet. The answers below are typed by hand, never computed.
const { serial, J, eq, lift, plan, session, using } = require('../lib/workout')('165');
const { assert } = require('../lib/harness');

const alike = (p, name, not, n) => p.evaluate(([a, b, c]) => _exAlike(a, b, c).map((e) => e.name), [name, not || [], n]);
const DAY = [lift('Bench Press', 3, 8, 185, { isMain: true }), lift('Overhead Press', 3, 8, 115), lift('Tricep Pushdown', 3, 12, 50)];

// What anybody in a gym would take instead, among the eight; and what must not be there at all.
const TAKE = {
  'Barbell Bench Press': [['DB Bench Press', 'Machine Chest Press', 'Smith Machine Bench Press'], /Squat|Row|Curl|Lateral Raise|Plank/],
  'Bench Press': [['DB Bench Press', 'Machine Chest Press'], /Squat|Row|Curl|Plank|^Bench Press$/],
  'Overhead Press': [['Seated DB Shoulder Press', 'Smith Machine Shoulder Press', 'Machine Shoulder Press'], /Bench|Row|Curl|Squat/],
  'Cable Fly': [['Pec Deck', 'Cable Crossover', 'DB Fly'], /Shoulder|Row|Rear Delt/],
  'DB Lateral Raise': [['Cable Lateral Raise'], /Bench|Leg|Calf|Curl$/],
  'Tricep Pushdown': [['Reverse Grip Pushdown', 'Single-Arm Cable Pushdown', 'Overhead Tricep Extension'], /Pulldown|Curl|Squat/],
  'Lat Pulldown': [['Underhand Lat Pulldown', 'Machine Pulldown', 'Chin Up'], /Press|Squat|Triceps/],
  'Barbell Row': [['Single Arm DB Row', 'Bent Over DB Row'], /^(?!.*Row)/],
  'Face Pull': [['Rear Delt Fly', 'Cable Rear Delt Fly', 'Band Pull Apart'], /Press|Curl|Squat/],
  'Barbell Curl': [['Preacher Curl', 'Cable Curl', 'DB Curl'], /Leg Curl|Nordic|Wrist|Press/],
  'Hammer Curl': [['Cross-Body Hammer Curl', 'Cable Rope Hammer Curl'], /Leg Curl|Press/],
  'Barbell Back Squat': [['Leg Press', 'Goblet Squat', 'Bulgarian Split Squat'], /Calf|Curl|Row|Pistol|Skater|Jump/],
  'Romanian Deadlift': [['Stiff-Leg Deadlift', 'Good Morning', 'Single-Leg Romanian Deadlift'], /Squat|Press|Barbell Curl|Calf/],
  'Conventional Deadlift': [['Romanian Deadlift', 'Stiff-Leg Deadlift'], /Press|Calf|Barbell Curl/],
  'Seated Leg Curl': [['Lying Leg Curl', 'Nordic Curl'], /Barbell Curl|Extension|Press|Hammer/],
  'Leg Extension': [['Sissy Squat'], /Leg Curl|Triceps|Calf/],
  'Standing Calf Raise': [['Seated Calf Raise', 'Donkey Calf Raise', 'Leg Press Calf Raise'], /Lateral|Front Raise|Leg Raise|Squat|Leg Curl|Sled|Jump/],
  'Hip Thrust': [['Glute Bridge', 'Single-Leg Hip Thrust'], /Press|Row|Leg Extension|Calf/],
  Plank: [['Hollow Body Hold'], /Press|Row|Squat|Crunch|Sit Up/],
  'Russian Twist': [['Bicycle Crunch', 'Cable Woodchop'], /Bench|Row|Squat|Plank/],
  'Triceps Pushdown': [['Reverse Grip Pushdown', 'Overhead Tricep Extension'], /Pulldown|Curl|Squat|^Tricep Pushdown$/],
  'Pull-Ups': [['Chin Up', 'Neutral Grip Pull Up', 'Lat Pulldown'], /Press|Squat|^Pull Up$/],
};
serial('A: twenty lifts, what anybody would take instead', () => using({ seed: plan(DAY) }, async (app, p) => {
  const wrong = [];
  for (const [name, [want, not]] of Object.entries(TAKE)) { const got = await alike(p, name); const miss = want.filter((w) => !got.includes(w)), odd = got.filter((g) => not.test(g)); if (got.length < 3 || got.length > 8 || miss.length || odd.length || got.includes(name)) wrong.push(name + ': ' + got.join(', ') + (miss.length ? ' | missing ' + miss.join(', ') : '') + (odd.length ? ' | odd ' + odd.join(', ') : '')); }
  assert(!wrong.length, '\n  ' + wrong.join('\n  '));
}));

// The names a coach or an owner writes, each with the library's entry it means (its cues stand behind it in the workout, too). Half of
// these found nothing, and a plain name could find another lift: Deadlift the sumo, Lunge the curtsy, Reverse Pec Deck the chest's.
const MEANS = {
  'Barbell Back Squat': 'Squat, Squats, Back Squat, Barbell Squat, Back Squats, BB Back Squat', 'Conventional Deadlift': 'Deadlift, Deadlifts, Barbell Deadlift', 'Romanian Deadlift': 'RDL, Romanian Deadlift (RDL), Dumbbell Romanian Deadlift, DB RDL, Romanian Deadlifts',
  'Barbell Bench Press': 'Bench, Bench Press, Flat Bench Press, Bench Press (Top Set), BB Bench Press', 'DB Bench Press': 'Dumbbell Bench Press, Flat Dumbbell Press, Dumbbell Press', 'Incline Dumbbell Press': 'Incline Press, Incline DB Press, Incline Dumbbell Bench Press, Dumbbell Incline Press', 'Incline Barbell Press': 'Incline Bench Press, Incline Barbell Bench Press',
  'Close Grip Bench Press': 'Close-Grip Bench Press', 'Seated DB Shoulder Press': 'Shoulder Press, Dumbbell Shoulder Press, Seated Dumbbell Shoulder Press, Seated Dumbbell Press, Standing Dumbbell Press, Standing DB Press, Dumbbell Standing Press', 'Overhead Press': 'Military Press, OHP, Standing Overhead Press, Barbell Overhead Press, Strict Press, Standing Press, Standing Barbell Press',
  'Barbell Row': 'Row, Rows, Bent Over Row, Bent-Over Barbell Row, Barbell Bent-Over Row, Barbell Rows', 'Single Arm DB Row': 'Dumbbell Row, One-Arm Dumbbell Row, Single-Arm Dumbbell Row', 'Seated Cable Row': 'Cable Row, Seated Row, Seated Cable Rows, Cable Seated Row', 'Chest Supported Row': 'Chest-Supported Row, Chest-Supported Dumbbell Row',
  'Pull Up': 'Pull-Up, Pull-Ups, Pullups, Pull Ups', 'Chin Up': 'Chin-Up, Chin-Ups, Chinups', 'Lat Pulldown': 'Lat Pull-Down, Pulldown, Pulldowns, Lat Pulldowns, Lat Pull Down', 'Push Up': 'Push-Up, Push-Ups, Pushups', Dips: 'Dip, Parallel Bar Dips, Weighted Dips, Tricep Dips',
  'Barbell Curl': 'Curl, EZ Bar Curl, EZ-Bar Curl, Barbell Curls', 'DB Curl': 'Bicep Curl, Biceps Curl, Dumbbell Curl, Dumbbell Bicep Curl, Dumbbell Curls', 'Hammer Curl': 'Hammer Curls, Dumbbell Hammer Curl', 'Incline DB Curl': 'Incline Dumbbell Curl', 'Seated Leg Curl': 'Leg Curl, Hamstring Curl, Leg Curls', 'Lying Leg Curl': 'Lying Hamstring Curl, Lying Leg Curls',
  'Tricep Pushdown': 'Triceps Pushdown, Tricep Pushdowns, Rope Pushdown, Triceps Rope Pushdown, Cable Pushdown', 'Overhead Tricep Extension': 'Triceps Extension, Overhead Triceps Extension, Cable Overhead Triceps Extension', 'Skull Crushers': 'Skull Crusher, Skullcrushers',
  'DB Lateral Raise': 'Lateral Raise, Lateral Raises, Dumbbell Lateral Raise, Side Lateral Raise, Side Raise', 'Rear Delt Fly': 'Rear Delt Flyes, Reverse Fly, Reverse Pec Deck, Rear Delt Raise', 'Face Pull': 'Face Pulls, Cable Face Pull', 'Cable Fly': 'Chest Fly, Cable Flyes, Cable Chest Fly, High-to-Low Cable Fly, Cable Fly High to Low', 'Low-to-High Cable Fly': 'Low to High Cable Fly, Cable Fly - Low to High', 'DB Fly': 'Dumbbell Fly, Dumbbell Flyes', 'Pec Deck': 'Pec Deck Fly, Machine Fly',
  'Leg Extension': 'Leg Extensions', 'Standing Calf Raise': 'Calf Raise, Calf Raises, Standing Calf Raises', 'Seated Calf Raise': 'Seated Calf Raises', 'Walking Lunge': 'Lunge, Lunges, Walking Lunges, Dumbbell Lunge, Dumbbell Walking Lunges', 'Bulgarian Split Squat': 'Split Squat, Bulgarian Split Squats, Dumbbell Bulgarian Split Squat', 'Step Up': 'Step-Up, Step-Ups, Dumbbell Step-Ups',
  'Hip Thrust': 'Hip Thrusts, Barbell Hip Thrust', 'Glute Bridge': 'Glute Bridges', 'Hanging Leg Raise': 'Leg Raise, Hanging Leg Raises', Crunch: 'Crunches', 'Cable Crunch': 'Cable Crunches, Kneeling Cable Crunch', 'Sit Up': 'Sit-Up, Sit-Ups, Situps', Plank: 'Planks, Front Plank, Plank Hold', 'Side Plank': 'Side Planks', 'Ab Wheel Rollout': 'Ab Wheel, Ab Wheel Rollouts, Ab Rollout',
  'Farmer Carry': 'Farmers Walk, Farmer\u2019s Walk, Farmers Carry', 'Barbell Shrug': 'Shrug, Shrugs, Barbell Shrugs', 'Good Morning': 'Good Mornings', 'Kettlebell Swing': 'Kettlebell Swings, KB Swing', 'Trap Bar Deadlift': 'Hex Bar Deadlift, Trap Bar Deadlifts', 'Goblet Squat': 'Goblet Squats, Dumbbell Goblet Squat', 'Lat Pulldown ': 'Lat Pulldown to Chest', 'Push Up ': 'Push-Up Plus', 'Front Squat': 'Barbell Front Squat', 'Arnold Press': 'Arnold Presses, Dumbbell Arnold Press',
};
// The same as other training apps write them, what the lift is done with in a bracket behind it.
const BRACKET = {
  'Barbell Bench Press': 'Bench Press (Barbell)', 'DB Bench Press': 'Bench Press (Dumbbell)', 'Smith Machine Bench Press': 'Bench Press (Smith Machine)', 'Incline Barbell Press': 'Incline Bench Press (Barbell)', 'Incline Dumbbell Press': 'Incline Bench Press (Dumbbell)', 'Smith Machine Incline Press': 'Incline Bench Press (Smith Machine)',
  'Decline Barbell Press': 'Decline Bench Press (Barbell)', 'Decline DB Press': 'Decline Bench Press (Dumbbell)', 'Machine Chest Press': 'Chest Press (Machine)', 'Incline Machine Press': 'Incline Chest Press (Machine)', 'DB Fly': 'Chest Fly (Dumbbell)', 'Pec Deck': 'Chest Fly (Machine)', 'Cable Fly': 'Chest Fly (Cable), Cable Fly Crossovers',
  'Barbell Back Squat': 'Squat (Barbell)', 'Smith Machine Squat': 'Squat (Smith Machine)', 'Pause Squat': 'Pause Squat (Barbell)', 'Box Squat': 'Box Squat (Barbell)', 'Hack Squat': 'Hack Squat (Machine)', 'Conventional Deadlift': 'Deadlift (Barbell), Deadlift (Dumbbell)', 'Romanian Deadlift': 'Romanian Deadlift (Barbell), Romanian Deadlift (Dumbbell)', 'Trap Bar Deadlift': 'Deadlift (Trap Bar)',
  'Overhead Press': 'Overhead Press (Barbell), Seated Overhead Press (Barbell)', 'Seated DB Shoulder Press': 'Overhead Press (Dumbbell), Shoulder Press (Dumbbell), Seated Overhead Press (Dumbbell), Standing Dumbbell Overhead Press', 'Machine Shoulder Press': 'Shoulder Press (Machine), Seated Shoulder Press (Machine)', 'Smith Machine Shoulder Press': 'Overhead Press (Smith Machine)', 'Arnold Press': 'Arnold Press (Dumbbell)',
  'DB Lateral Raise': 'Lateral Raise (Dumbbell), Seated Lateral Raise (Dumbbell)', 'Cable Lateral Raise': 'Lateral Raise (Cable), Lateral Cable Raise', 'Front Raise': 'Front Raise (Dumbbell)', 'Rear Delt Fly': 'Rear Delt Reverse Fly (Dumbbell)', 'Upright Row': 'Upright Row (Barbell)', 'Barbell Shrug': 'Shrug (Barbell)',
  'Barbell Row': 'Bent Over Row (Barbell)', 'Bent Over DB Row': 'Bent Over Row (Dumbbell)', 'Pendlay Row': 'Pendlay Row (Barbell)', 'Seated Cable Row': 'Seated Row (Cable), Seated Cable Row - V Grip (Cable)', 'Machine Low Row': 'Seated Row (Machine)', 'Lat Pulldown': 'Lat Pulldown (Cable), Lat Pulldown (Machine)', 'Close Grip Lat Pulldown': 'Lat Pulldown - Close Grip (Cable)', 'Straight Arm Pulldown': 'Straight Arm Lat Pulldown (Cable)', 'Pull Up': 'Pull Up (Assisted)',
  'Barbell Curl': 'Bicep Curl (Barbell)', 'DB Curl': 'Bicep Curl (Dumbbell)', 'Cable Curl': 'Bicep Curl (Cable)', 'Machine Curl': 'Bicep Curl (Machine)', 'Hammer Curl': 'Hammer Curl (Dumbbell)', 'Preacher Curl': 'Preacher Curl (Barbell)', 'Reverse Curl': 'Reverse Curl (Barbell)',
  'Skull Crushers': 'Skullcrusher (Barbell), Lying Triceps Extension', 'DB Skull Crusher': 'Skullcrusher (Dumbbell)', 'Overhead Tricep Extension': 'Triceps Extension (Cable), Triceps Extension (Dumbbell)', 'Tricep Pushdown': 'Triceps Pushdown (Cable - Straight Bar)',
  'Leg Press': 'Leg Press (Machine)', 'Leg Extension': 'Leg Extension (Machine), Seated Leg Extension', 'Lying Leg Curl': 'Lying Leg Curl (Machine)', 'Seated Leg Curl': 'Seated Leg Curl (Machine)', 'Nordic Curl': 'Nordic Hamstrings Curls', 'Leg Press Calf Raise': 'Calf Press (Machine)', 'Standing Calf Raise': 'Standing Calf Raise (Machine)', 'Walking Lunge': 'Lunge (Dumbbell)',
  'Hip Thrust': 'Hip Thrust (Barbell), Hip Thrust (Machine)', 'Hip Abduction': 'Hip Abduction (Machine)', 'Hip Adduction': 'Hip Adduction (Machine)', 'Good Morning': 'Good Morning (Barbell)', 'Back Extension': 'Back Extension (Hyperextension)', 'Russian Twist': 'Russian Twist (Weighted)',
};
// What kind of lift it is can stand in the bracket too: read past it, "Deadlift (Romanian)" had the cues of a conventional one.
const KIND = { 'Romanian Deadlift': 'Deadlift (Romanian)', 'Sumo Deadlift': 'Deadlift (Sumo)', 'Conventional Deadlift': 'Deadlift (Conventional)', 'Seated Calf Raise': 'Calf Raise (Seated)', 'Lying Leg Curl': 'Leg Curl (Lying)', 'Front Squat': 'Squat (Front)', 'Incline Barbell Press': 'Bench Press (Incline), Bench Press (Incline Barbell)', 'Close Grip Bench Press': 'Bench Press (Close Grip)',
  'Hammer Curl': 'Curl (Hammer)', 'Reverse Lunge': 'Lunge (Reverse)', 'T-Bar Row': 'Row (T-Bar)', 'DB Lateral Raise': 'Raise (Lateral)', 'Overhead Press': 'Press (Overhead)', 'Weighted Pull Up': 'Pull-Up (Weighted)' };
// Names cut short, and what a machine is called in the gym. The page before found most of them by their letters; without a line of
// their own here they had lost their cues in the open workout (seen 29 Dec 2026, before it went out).
const SHORT = {
  'DB Bench Press': 'DB Bench, Dumbbell Bench, Flat DB Bench, Dumbbell Chest Press', 'Smith Machine Bench Press': 'Smith Machine Bench, Smith Bench Press, Smith Bench', 'Machine Chest Press': 'Machine Bench Press, Machine Bench, Machine Press, Hammer Strength Chest Press, Plate-Loaded Chest Press',
  'Barbell Bench Press': 'Barbell Bench, BB Bench, Flat Bench', 'Incline Barbell Press': 'Incline Bench, Incline Barbell Bench', 'Incline Dumbbell Press': 'Incline DB Bench, Incline Dumbbell Bench', 'Close Grip Bench Press': 'Close-Grip Bench, Close Grip Bench', 'Decline Barbell Press': 'Decline Bench',
  'Single-Arm Cable Press': 'Cable Press', 'DB Pullover': 'Pullover, Dumbbell Pullover', 'Machine Low Row': 'Low Row, Hammer Strength Row', 'Machine High Row': 'High Row, Hammer Strength High Row', 'Power Clean': 'Clean, Cleans, Barbell Clean',
  'Single-Arm DB Tricep Kickback': 'Kickback, Kickbacks, Tricep Kickback, Triceps Kickbacks, Dumbbell Kickback', 'Cable Glute Kickback': 'Glute Kickback, Glute Kickbacks', 'Reverse Hyper': 'Reverse Hyperextension', 'Back Extension': 'Hyperextension, Hyperextensions', 'Hip Adduction': 'Adductor Machine', 'Hip Abduction': 'Abductor Machine',
  'Smith Machine Squat': 'Smith Squat, Smith Machine Back Squat', 'Power Snatch': 'Snatch, Snatches', 'Cable Woodchop': 'Woodchop, Woodchopper, Wood Chops, Cable Woodchopper, Cable Wood Chop', 'Pec Deck ': 'Pec Dec',
};
// With the body alone: what can be done so is the library's own lift. One of a bar or a machine is not (it stands in NEAR below): typed
// as "Bodyweight Squat" the barbell's was "on this day" already, and no own exercise could be made.
const BODY = { 'Push Up': 'Bodyweight Push-Ups', 'Pull Up': 'Bodyweight Pull-Ups, Body Weight Pull Up', Dips: 'Bodyweight Dips', 'Walking Lunge': 'Bodyweight Lunge, Body Weight Lunges', 'Inverted Row': 'Bodyweight Row, Body Weight Rows', 'Bodyweight Skull Crusher': 'Body Weight Skull Crushers', Plank: 'Bodyweight Plank', 'Back Extension': 'Bodyweight Back Extension', 'Russian Twist': 'Bodyweight Russian Twist' };
// A lift with something said about it that makes it another one: not the library's lift (it is offered beside it, and an own one is
// made for it), but its cues and its muscles are the nearest there are.
const NEAR = { 'Single-Arm Front Raise': 'Front Raise', 'Incline Front Raise': 'Front Raise', 'Single-Leg Leg Press': 'Leg Press', 'Single-Leg Leg Extensions': 'Leg Extension', 'Decline Crunch': 'Crunch', 'Reverse Hip Thrust': 'Hip Thrust', 'Incline Cable Fly': 'Cable Fly', 'Single-Arm Overhead Press': 'Overhead Press', 'One-Arm Farmer Carry': 'Farmer Carry', 'Press': 'Overhead Press', 'Barbell Press': 'Overhead Press',
  'Bodyweight Squat': 'Barbell Back Squat', 'Body Weight Squats': 'Barbell Back Squat', 'Bodyweight Hip Thrust': 'Hip Thrust', 'Bodyweight Bulgarian Split Squat': 'Bulgarian Split Squat', 'Bodyweight Calf Raises': 'Standing Calf Raise', 'Bodyweight Bicep Curl': 'DB Curl', 'Hanging Knee Raise': 'Hanging Leg Raise',
  'Side Bends': 'DB Side Bend', 'High Pull': 'Barbell High Pull', 'Knee Raise': 'Captain\'s Chair Knee Raise', 'Clean and Press': 'Kettlebell Clean and Press', 'Hip Extension': '45\u00b0 Hip Extension', 'Y Raise': 'Incline Y Raise', 'Hollow Body': 'Hollow Body Hold' };
const NOTHING = ['Shrug (Dumbbell)', 'Lateral Raise (Machine)', 'Treadmill', 'Stretching', 'Jump Rope', 'Mobility Flow', 'Mystery Press Thing', 'Neck Curl Extension', 'Leg Day Finisher', 'Reverse', 'Cable', 'Up', 'Dumbbell Shrug', 'Machine Squat', 'Reverse Hip Thrust', ''];
serial('A: the names people write find the entry they mean, and every entry itself', () => using({ seed: plan(DAY) }, async (app, p) => {
  const got = await p.evaluate(([M, no]) => {
    const say = (n) => { const e = _exLibEntry(n); return e ? e.name : '-'; }, wrong = [];
    M.flatMap((T) => Object.entries(T)).forEach(([want, names]) => names.split(', ').forEach((n) => { if (say(n) !== want.trim()) wrong.push(n + ': ' + say(n) + ', not ' + want); }));
    no.forEach((n) => { if (say(n) !== '-') wrong.push(n + ': ' + say(n) + ', not -'); });
    getAllExercises().forEach((e) => { if (say(e.name) !== e.name) wrong.push(e.name + ': ' + say(e.name)); });
    ['Lunge', 'Leg Press'].forEach((n) => { saveCustomExercise({ name: n, cat: 'Legs', muscles: 'Mine', equip: 'Bodyweight', desc: '', tips: ['Mine'], _custom: true }); if ((_exLibEntry(n.toLowerCase()) || {}).muscles !== 'Mine') wrong.push('the owner\u2019s own ' + n + ' is not found first'); });
    saveCustomExercise({ name: 'Garage Rows', cat: 'Pull', muscles: 'Mine', equip: 'Barbell', desc: '', tips: ['Mine'], _custom: true }); if (say('Garage-Row') !== 'Garage Rows') wrong.push('the owner\u2019s own in another spelling: ' + say('Garage-Row'));
    return wrong;
  }, [[MEANS, BRACKET, KIND, SHORT, BODY], NOTHING]);
  assert(!got.length, got.length + ' wrong\n  ' + got.join('\n  '));
}));

// A name that is no more than another way to write the library's lift, and one that says how it is done or with what else: that one has the
// lift's cues, but it is an exercise of its own. With "Paused Bench Press" on a day or in the logs the bench press itself could not be found or
// added any more (seen 29 Dec 2026, before it went out).
const WRITTEN = { 'Barbell Bench Press': 'Bench Press, Bench, Flat Barbell Bench Press, Bench Press (Barbell), Bench Press (Top Set), Bench Press (Heavy)', 'Barbell Back Squat': 'Squat, Back Squats, BB Back Squat', 'Overhead Press': 'OHP, Military Press, Standing Overhead Press, Standing Barbell Overhead Press, Standing Barbell Press', 'Pull Up': 'Pull-Ups, Pullups', 'Romanian Deadlift': 'RDL, DB RDL, Deadlift (Romanian)', 'Seated Calf Raise': 'Calf Raise (Seated)', 'Incline Barbell Press': 'Bench Press (Incline)',
  'Hip Thrust': 'Barbell Hip Thrust, Hip Thrusts', 'Face Pull': 'Cable Face Pull', 'Goblet Squat': 'Dumbbell Goblet Squat', 'Tricep Pushdown': 'Triceps Pushdown, Cable Pushdown', 'DB Lateral Raise': 'Lateral Raises, Lateral Raise (Dumbbell)', 'Seated DB Shoulder Press': 'Dumbbell Shoulder Press, Shoulder Press (Dumbbell)', 'Walking Lunge': 'Lunges, Dumbbell Lunge', 'Seated Cable Row': 'Seated Row, Seated Cable Rows, Seated Row (Cable)',
  'Barbell Curl': 'EZ Bar Curl', 'Weighted Pull Up': 'Weighted Pull-Ups', 'Inverted Row': 'Bodyweight Row', 'Trap Bar Deadlift': 'Deadlift (Trap Bar), Hex Bar Deadlift', 'Smith Machine Bench Press': 'Bench Press (Smith Machine)' };
const BESIDE = 'Paused Bench Press, Bench Press (Paused), Tempo Squat, Pause Deadlift, Assisted Pull-Ups, Pull Up (Assisted), Weighted Dips, Machine Dips, Knee Push-Ups, Push-Up Plus, Seated Overhead Press, Standing Dumbbell Overhead Press, Standing Dumbbell Press, Rope Pushdown, Alternating Dumbbell Curl, Heavy Deadlift, Barbell Row (Underhand), Lat Pulldown to Chest, Lat Pulldown (Machine), Hip Thrust (Machine), Machine Hip Thrust, Dumbbell Hip Thrust, Deadlift (Dumbbell), Barbell Lunge, Hanging Knee Raise, Single-Arm Lateral Raise, High-to-Low Cable Fly, Cable Fly High to Low, Side Bends, Mystery Move';
serial('A: another way to write a lift is that lift, one done another way stands beside it', () => using({ seed: plan(DAY) }, async (app, p) => {
  const got = await p.evaluate(([W, B]) => { const say = (n) => (_exLibSame(n) || { name: '-' }).name, wrong = []; Object.entries(W).forEach(([want, names]) => names.split(', ').forEach((n) => { if (say(n) !== want) wrong.push(n + ': ' + say(n) + ', not ' + want); })); B.split(', ').forEach((n) => { if (say(n) !== '-') wrong.push(n + ': ' + say(n) + ', not -'); });
    getAllExercises().forEach((e) => { if (say(e.name) !== e.name) wrong.push(e.name + ': ' + say(e.name)); }); saveCustomExercise({ name: 'Garage Rows', cat: 'Pull', muscles: 'Mine', equip: 'Barbell', desc: '', tips: [], _custom: true }); [['Garage-Row', 'Garage Rows'], ['Paused Garage Row', '-']].forEach(([n, w]) => { if (say(n) !== w) wrong.push(n + ': ' + say(n) + ', not ' + w); }); return wrong; }, [WRITTEN, BESIDE]);
  assert(!got.length, got.length + ' wrong\n  ' + got.join('\n  '));
}));
serial('A: with one done another way in the logs or on the day the lift itself is offered still', () => using({ seed: plan(DAY.concat(lift('Paused Bench Press', 3, 5, 165), lift('Assisted Pull-Ups', 3, 8, 0)), { seed: { kt_sessions: J([session(-3, { 'Tempo Squat': [[135, 5]], 'Assisted Pull-Ups': [[0, 8]], 'Dumbbell Hip Thrust': [[50, 10]] })]) } }) }, async (app, p) => {
  const all = await p.evaluate(() => { const N = (l) => l.map((e) => e.name), D = _exDone(), at = (n) => N(getAllExercises().map((e) => _exAs(e, D))).includes(n); return [['Barbell Back Squat', 'Pull Up', 'Hip Thrust'].map(at), N(_exFind('squat')).includes('Barbell Back Squat'), N(_exFind('pull up')).includes('Pull Up'), Object.keys(_exHave(['Paused Bench Press', 'Assisted Pull-Ups', 'Shoulder Press'])), N(_exForDay('Pull', ['Assisted Pull-Ups', 'Barbell Row'], 20)).includes('Pull Up'), N(_exAlike('Paused Bench Press', [], 8)).includes('Barbell Bench Press'), N(_exAlike('Chin Up', ['Assisted Pull-Ups'], 8)).includes('Pull Up')]; });
  eq(all, [[true, true, true], true, true, ['Paused Bench Press', 'Assisted Pull-Ups', 'Shoulder Press', 'Seated DB Shoulder Press'], true, true, true], 'found, not taken for one of the day, and offered instead of it');
}));

serial('A: a lift that is another one by a word of its name has the cues and the muscles of the lift in it', () => using({ native: true, seed: plan(DAY.concat(lift('Single-Arm Front Raise', 3, 12, 15), lift('DB Bench', 3, 10, 50), lift('Mystery Move', 3, 10, 50))) }, async (app, p) => {
  const got = await p.evaluate((names) => names.map((n) => [n, _exLibEntry(n) ? _exLibEntry(n).name : '-', _exLibNear(n) ? _exLibNear(n).name : '-']), Object.keys(NEAR).concat('Mystery Move', 'DB Bench', 'Machine', 'Up', ''));
  eq(got, Object.entries(NEAR).map(([n, e]) => [n, '-', e]).concat([['Mystery Move', '-', '-'], ['DB Bench', 'DB Bench Press', 'DB Bench Press'], ['Machine', '-', '-'], ['Up', '-', '-'], ['', '-', '-']]), 'the library\u2019s own, and the nearest');
  const raise = await alike(p, 'Single-Arm Front Raise', ['Bench Press']); assert(raise.includes('Front Raise') && raise.length >= 3 && !raise.some((n) => /Row|Curl|Squat/.test(n)), 'instead of it, the lift itself among them: ' + raise.join(', '));
  await app.start(); const cues = async (n) => { await p.evaluate((x) => openRunnerCueSheet(x), n); const t = await app.raw('#runnerCueOverlay'); await p.evaluate(() => closeRunnerCueSheet()); return !/No cues on file/.test(t); };
  eq([await cues('Single-Arm Front Raise'), await cues('DB Bench'), await cues('Mystery Move')], [true, true, false], 'their cues in the open workout');
  await app.pill(4); eq([(await app.face())[1], /CUES/.test(await app.raw('#runner-root .kt-r-card[onclick]'))], ['Single-Arm Front Raise', true], 'and on the card before the first set');
}));

// The machine is taken, or there is none: of six, three at most are done with the same thing alone, and at home what can be done
// there leads. The kinds are read off the library's own words for what a lift is done with.
const ONLY = (p, name, not, n) => p.evaluate(([a, b, c]) => { const kind = (q) => (/cable/i.test(q) ? 'cable' : '') + (/(^|[^e]) ?machine|pec deck/i.test(q.replace(/cable machine/ig, '')) ? 'machine' : '') + (/barbell|ez bar|landmine/i.test(q) ? 'bar' : '') + (/dumbbell|kettlebell/i.test(q) ? 'db' : '') + (/bodyweight|none|pull up bar|rings/i.test(q) ? 'body' : ''); return _exAlike(a, b, c).map((e) => [e.name, kind(e.equip || 'none')]); }, [name, not || [], n]);
serial('A: not all of them on the same machine, and at home what can be done there leads', () => using({ seed: plan(DAY) }, async (app, p) => {
  const T = [['Lat Pulldown', 'cable', ['Chin Up']], ['Cable Fly', 'cable', ['Pec Deck', 'DB Fly']], ['Tricep Pushdown', 'cable', ['Skull Crushers']], ['Seated Cable Row', 'cable', ['Barbell Row']], ['Barbell Bench Press', 'bar', ['DB Bench Press', 'Machine Chest Press']], ['Barbell Curl', 'bar', ['DB Curl']], ['Leg Extension', 'machine', []]], wrong = [];
  for (const [n, own, want] of T) { const got = await ONLY(p, n, [], 6), names = got.map((x) => x[0]); if (got.length !== 6 || got.filter((x) => x[1] === own).length > 3 || want.some((w) => !names.includes(w))) wrong.push(n + ': ' + got.map((x) => x.join(' ')).join(', ')); }
  assert(!wrong.length, '\n  ' + wrong.join('\n  '));
  await p.evaluate(() => { lsSet('kt_profile', { equipment: 'Dumbbells and a bench at home' }); }); for (const n of ['Dumbbell Row', 'Dumbbell Bench Press', 'Dumbbell Shoulder Press', 'Goblet Squat']) { const got = await ONLY(p, n, [], 4); assert(got.length === 4 && got.every((x) => /db|body/.test(x[1])), n + ' at home: ' + got.map((x) => x.join(' ')).join(', ')); }
  await p.evaluate(() => { lsSet('kt_profile', { equipment: 'Bodyweight only' }); }); const up = await ONLY(p, 'Push Up', [], 4); assert(up.length === 4 && up.every((x) => /body/.test(x[1])), 'with nothing: ' + up.map((x) => x.join(' ')).join(', '));
}));

serial('A: nothing that stands on the day, the ones done before in front, no more than asked for', () => using({ seed: plan(DAY, { seed: { kt_sessions: J([session(-3, { 'Machine Chest Press': [[140, 10]] }), session(-9, { 'Incline Machine Press': [[90, 10]] })]) } }) }, async (app, p) => {
  const got = await alike(p, 'Bench Press', ['DB Bench Press']);
  eq(got.slice(0, 1), ['Machine Chest Press'], 'the one done last week leads: ' + got.join(', ')); assert(!got.includes('DB Bench Press'), 'one of the day is not offered: ' + got.join(', '));
  eq((await alike(p, 'Bench Press', [], 3)).length, 3, 'three');
}));

// Under another name than the library's, a lift done before is offered as it is written in the logs, or its history would split in two.
serial('A: a lift done before keeps the name it was logged under, and one of the day is known by any name', () => using({ seed: plan(DAY, { seed: { kt_sessions: J([session(-3, { 'Dumbbell Shoulder Press': [[45, 10]], 'Machine Shoulder Press (Paused)': [[90, 8]] }), session(-12, { 'Seated Dumbbell Press': [[45, 9]] })]) } }) }, async (app, p) => {
  const got = await alike(p, 'Overhead Press'); eq(got[0], 'Dumbbell Shoulder Press', 'as it was logged last: ' + got.join(', ')); assert(!got.includes('Seated DB Shoulder Press') && got.includes('Machine Shoulder Press'), 'once, and a lift with a bracket is another: ' + got.join(', '));
  assert(!(await alike(p, 'Overhead Press', ['Shoulder Press'])).some((n) => /^(Dumbbell|Seated DB) Shoulder Press$/.test(n)), 'on the day under a third name');
}));

serial('A: a lift of the owner\u2019s own: by its muscles where it names them, else by its group; a name nobody knows gives none', () => using({ seed: plan(DAY) }, async (app, p) => {
  await p.evaluate(() => { saveCustomExercise({ name: 'Rope Thing', cat: 'Push', muscles: 'Triceps', equip: 'Cable Machine', desc: '', tips: [], _custom: true }); saveCustomExercise({ name: 'Garage Move', cat: 'Legs', muscles: 'Not specified', equip: 'Not specified', desc: '', tips: [], _custom: true }); });
  const rope = await alike(p, 'Rope Thing'), garage = await alike(p, 'Garage Move'); assert(rope.includes('Tricep Pushdown'), 'triceps: ' + rope.join(', '));
  assert(garage.length === 8 && garage[0] === 'Barbell Back Squat', 'its group, the well known first: ' + garage.join(', ')); eq(await alike(p, 'Xyzzy Qwerty'), [], 'an unknown one');
}));

// Five hundred workouts read name by name took 0.2 s on a Mac: a name is looked up once, however often it was logged.
serial('A: a long log costs nothing: each name in it is looked up once', () => using({ seed: plan(DAY, { seed: { kt_sessions: J(Array.from({ length: 60 }, (_, i) => session(-1 - i, { 'Bench Press': [[185, 5]], 'Pull-Ups': [[0, 8]], 'Odd Thing': [[20, 8]] }))) } }) }, async (app, p) => {
  const n = await p.evaluate(() => { const real = _exLibEntry; let n = 0; _exLibEntry = (x) => { n++; return real(x); }; _exAlike('Overhead Press', ['Tricep Pushdown']); _exLibEntry = real; return n; });
  assert(n <= 6, n + ' looked up for three names in the log');
}));

// What a lift was done with last, beside it; and what an open day still lacks.
const DONE = { kt_sessions: J([session(-3, { 'Dumbbell Shoulder Press': [[45, 10], [50, 8]], 'Pull-Ups': [[0, 9], [0, 7]], Plank: [[0, 45]], 'Pec Deck': [[110, 12]] }), session(-9, { 'Dumbbell Shoulder Press': [[60, 5]], 'Machine Chest Press': [[140, 10]] })]) };
serial('A: what a lift was done with last, in words', () => using({ seed: plan(DAY, { seed: DONE }) }, async (app, p) => {
  eq(await p.evaluate(() => ['Dumbbell Shoulder Press', 'Pull-Ups', 'Plank', 'Leg Press'].map((n) => _exLast(n))), ['50 lb last time', '9 reps last time', '45 s last time', ''], 'the newest workout\u2019s, not the best'); await p.evaluate(() => { setUnitW('kg'); }); eq(await p.evaluate(() => _exLast('Pec Deck')), '50 kg last time', 'in the unit on screen');
}));
serial('A: for a day: its own group, nothing it has under any name, what was done before first', () => using({ seed: plan(DAY, { seed: DONE }) }, async (app, p) => {
  const of = (slot, not, n) => p.evaluate(([a, b, c]) => _exForDay(a, b, c).map((e) => e.name), [slot, not || [], n]);
  const push = await of('Push', ['Bench Press', 'Overhead Press', 'Tricep Pushdown']); eq(push.slice(0, 5), ['Dumbbell Shoulder Press', 'Pec Deck', 'Machine Chest Press', 'Incline Dumbbell Press', 'Cable Fly'].sort((a, b) => push.indexOf(a) - push.indexOf(b)), 'done before, then the well known: ' + push.join(', '));
  eq(push.length, 10, 'ten'); assert(!push.some((n) => /^(Barbell Bench Press|Overhead Press|Tricep Pushdown)$/.test(n)), 'none of the day: ' + push.join(', '));
  eq((await of('Push', ['Barbell Row', 'Lat Pulldown', 'Bench Press'], 3)), ['Pull-Ups', 'Seated Cable Row', 'Chest Supported Row'], 'a day of rows takes more of them, whatever it is called'); eq((await of('Legs2', []))[0], 'Barbell Back Squat', 'an empty one goes by its slot'); eq((await of('Arms', ['Barbell Curl', 'Hammer Curl', 'Tricep Pushdown'], 4)), ['Overhead Tricep Extension', 'Close Grip Bench Press', 'Incline DB Curl', 'Preacher Curl'], 'arms'); eq((await of('Day6', [])).length, 10, 'one with neither takes any');
}));

const FOUR = DAY.concat(lift('Seated DB Shoulder Press', 3, 10, 40));   // the likest one stands on the day itself
serial('B: Routines: a swap opens on them, typing searches all', () => using({ native: true, seed: plan(FOUR, { seed: { kt_sessions: J([session(-3, { 'Arnold Press': [[35, 10]] })]) } }) }, async (app, p) => {
  const S = '#rtSheet ', hits = () => p.$$eval(S + '.kt-bd-hit', (a) => a.map((e) => e.dataset.n));
  await p.evaluate(() => { switchTab('settings'); openRoutines('Push'); }); await p.click('#rt-card-Push .kt-rt-open[data-n="Overhead Press"]'); await p.click(S + 'button:has-text("Change exercise")');
  assert(/Works the same muscles/.test(await app.raw(S + '.kt-bd-pick')), 'it says so'); eq((await hits()).slice(0, 2), ['Arnold Press', 'Smith Machine Shoulder Press'], 'the first two'); eq(await p.$$eval(S + '.kt-bd-hit span', (a) => a.slice(0, 2).map((e) => e.textContent)), ['35 lb last time', 'Push'], 'and what they were done with');
  await p.type('#rtSwapSearch', 'curl'); const found = await hits(); assert(found.length === 10 && found.every((n) => /curl/i.test(n)), 'typing: ' + found.join(', ')); assert(!/Works the same muscles/.test(await app.raw(S + '.kt-bd-pick')), 'and no longer said');
  await p.click(S + '.kt-bd-hit[data-n="Barbell Curl"]'); eq(await app.raw('#rtEditTitle'), 'Barbell Curl', 'any exercise can be taken');
}));

serial('B: Routines: Add exercise opens on what the day lacks', () => using({ native: true, seed: plan(FOUR, { seed: { kt_sessions: J([session(-3, { Dips: [[25, 10]] })]) } }) }, async (app, p) => {
  const C = '#rt-card-Push '; await p.evaluate(() => { switchTab('settings'); openRoutines('Push'); }); await p.click(C + 'button:text-is("+ Add exercise")'); const hits = () => p.$$eval(C + '.kt-bd-hit', (a) => a.map((e) => [e.dataset.n, e.querySelector('span').textContent]));
  const h = await hits(); eq([h[0], h[1], h.length], [['Dips', '25 lb last time'], ['Incline Dumbbell Press', 'Push'], 10], 'the list'); await p.setViewportSize({ width: 320, height: 568 }); eq(await p.$$eval(C + '.kt-bd-hit span', (x) => x.filter((e) => e.getClientRects().length > 1 || e.offsetHeight > 24).length), 0, 'each on one line on the narrowest phone'); await p.type('#rtSearch', 'curl'); assert((await hits()).every((x) => /curl/i.test(x[0])), 'typing searches all'); await p.click(C + '.kt-bd-hit[data-n="Hammer Curl"]'); assert((await app.week(6)).some((r) => r.name === 'Hammer Curl'), 'and it is taken');
}));

serial('B: an empty day: Add another opens on what is not picked yet', () => using({ native: true, seed: plan(FOUR, { seed: { kt_sessions: J([session(-3, { 'Zottman Curl': [[25, 10]] })]) } }) }, async (app, p) => {
  const S = '#bdSheet '; await p.evaluate(() => { switchTab('settings'); openBuildDay('Arms'); }); const have = await p.$$eval(S + '.kt-bd-n', (a) => a.map((e) => e.firstChild.textContent)); await p.click(S + 'button:text-is("+ Add another")');
  const hits = await p.$$eval(S + '.kt-bd-hit', (a) => a.map((e) => [e.dataset.n, e.querySelector('span').textContent])); eq([hits[0], hits.length], [['Zottman Curl', '25 lb last time'], 12], 'the list'); assert(!hits.some((x) => have.includes(x[0])), 'none of those that stand there: ' + J(have)); eq(hits.map((x) => x[0]).join(', '), 'Zottman Curl, Tricep Pushdown, Overhead Tricep Extension, Incline DB Curl, Preacher Curl, Single-Arm DB Tricep Kickback, Floor Press, Cable Curl, Concentration Curl, Board Press, Diamond Push Up, Bench Dips', 'arms alone');
}));

serial('B: the open workout: a swap opens on them, an added one as before', () => using({ native: true, seed: plan(FOUR, { seed: { kt_sessions: J([session(-3, { 'Arnold Press': [[35, 10]] })]) } }) }, async (app, p) => {
  const L = '#runner-ex-picker-list', heads = () => p.$$eval(L + ' > div', (a) => a.map((e) => e.textContent.trim()).filter(Boolean)), first = () => p.$$eval(L + ' button[data-n]', (a) => a.slice(0, 2).map((e) => e.dataset.n));
  await app.start(); await app.pill(2); await app.edit(); await p.click('#runner-ex-edit-sheet [onclick*="_openRunnerExPicker()"]');
  eq([(await heads())[0], await first()], ['Works the same muscles', ['Arnold Press', 'Smith Machine Shoulder Press']], 'a swap');
  const says = await p.$$eval(L + ' button[data-n="Arnold Press"]', (a) => a.map((e) => /35 lb last time/.test(e.textContent))); eq([says[0], says[1], says[says.length - 1]], [true, true, false], 'the short lists say what it was done with, the long one does not');
  await p.evaluate(() => closeRunnerExEdit()); await app.wait(400); await app.edit(); await app.sheet('+ Add exercise after'); assert((await heads())[0] !== 'Works the same muscles', 'an added one: ' + (await heads())[0]);
}));
