extends RefCounted

# Indexed by the authored act files. The book's epilogue (99) is scene chapter 37.
const QUESTIONS := [
	"Who was travelling before the road fell quiet?",
	"If the hub breaks again, who will still be on the road when darkness comes?",
	"A cart leaves tracks. What can they tell the families without guessing who laid the wire?",
	"Which part of the account belongs to the people waiting at home?",
	"Who was Harl to Elna before anyone needed his bell?",
	"How can Greyfen keep the chapel quiet until the living are safe?",
	"What does the one who came back need tonight?",
	"Can Pell get care without giving away the person who helped him?",
	"Which part of Oren’s story can be laid to rest, and which part still needs a witness?",
	"Would the crossing I remember bear the weight of a cart today?",
	"Whose name might still be legible on the edge of a burned page?",
	"What may go into the public account without giving away a family’s door?",
	"What will get the medicine through the last stretch of road intact?",
	"Who is still inside the mill, and whose living depends on what survives?",
	"Who takes the weight when a smith can no longer grip the work?",
	"Is there still room for an ordinary evening before the bell goes again?",
	"How many places will the kitchen need when the next cart comes in?",
	"Who has eaten, and who knows when the next load will leave?",
	"Can a real load reach the other bank and come off the boat safely?",
	"What would let the people on this road pass without another fight?",
	"What must be given back even if nobody agrees to speak?",
	"Who will stay at the rear until the last person gets clear?",
	"Whose work stopped when the keeper turned the key?",
	"Which seal belongs to the command, and which to what happened afterward?",
	"Can a household refuse the terms and still receive its bread?",
	"What can the last witness say from his own memory?",
	"What did I leave out of my own account of the retreat?",
	"What would let somebody sleep here safely for one night?",
	"Can the first arrivals find a bed, clean linen and a dry place for their papers?",
	"Who gets to decide how much of a private life can be copied?",
	"Will the next watch know what to do when a promise comes due?",
	"How can someone prove they refused after the original leaves their hands?",
	"Can anyone speak freely while a ration depends on their answer?",
	"What will each way of keeping the oath ask of the people living here?",
	"What must be carried when the old protection can no longer hold?",
	"How do we get both households through when the river takes the road?",
	"What is still owed when the last load has been counted?",
	"Six months on, who is carrying the work we left behind?"
]

static func purpose(scene: Dictionary) -> String:
	var n := int(scene.get("chapter",0))
	return QUESTIONS[n] if n >= 0 and n < QUESTIONS.size() else ""

# Keep the actual wording after resolving variants, never the unchosen alternatives.
# One short entry per scene, while evidence and the decision history retain custody.
static func remember(state: Node, scene: Dictionary, beat: Dictionary, option: Dictionary, words: String) -> void:
	var serial := int(state.get_flag("novel_account_order",0)) + 1
	state.set_flag("novel_account_order",serial)
	var action := str(beat.get("prompt",""))
	var answer := str(option.get("label",""))
	if answer not in ["","Listen",action]: action += " · "+answer
	state.set_flag("novel_account_"+str(scene.id),{"order":serial,"action":action,"result":words})

static func journal_stories(state: Node, quests: Node, acts: Array) -> Array[Dictionary]:
	var pages: Array[Dictionary] = []
	if quests != null: pages.append_array(quests.journal_stories())
	if state == null: return pages
	var notes: Array[Dictionary] = []
	for act: Array in acts:
		for scene: Dictionary in act:
			var entry := entry_for_scene(state,scene)
			if not entry.is_empty(): notes.append(entry)
	notes.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return int(a.order) > int(b.order))
	pages.append_array(notes)
	return pages

static func entry_for_scene(state: Node, scene: Dictionary) -> Dictionary:
	var id := str(scene.id)
	var count := int(state.get_flag("novel_step_"+id,0))
	if count <= 0: return {}
	var note: Dictionary = state.get_flag("novel_account_"+id,{})
	var complete := bool(state.get_flag("novel_done_"+id,false))
	var paragraphs := PackedStringArray([purpose(scene)])
	if not note.is_empty():
		paragraphs.append(str(note.action))
		if not str(note.result).is_empty(): paragraphs.append(str(note.result))
	else:
		paragraphs.append("Earlier journey · %d steps recorded. The wording was not kept." % count)
	var heading := "Epilogue" if int(scene.chapter)==37 else "Chapter %d" % int(scene.chapter)
	return {"id":"account:"+id,"title":heading+" · "+str(scene.title),"body":"\n\n".join(paragraphs),"order":int(note.get("order",0)),"status":"completed" if complete else "recorded"}
