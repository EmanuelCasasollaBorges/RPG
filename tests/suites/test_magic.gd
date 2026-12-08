extends TestSuite
## Catálogos de magias e de talentos e o que um herói sabe conjurar.

const _MAGE := "mage"
const _CLERIC := "cleric"


func test_catalogs_are_valid() -> void:
	var catalog := JsonCatalog.new()
	var spells := catalog.load_from(SpellCatalog.DIRECTORY, SpellSchema.SPELL)
	check(catalog.problems.is_empty(), "magias: %s" % "\n".join(catalog.problems))
	var problems := SpellCatalog.find_problems(spells)
	check(problems.is_empty(), "magias: %s" % "\n".join(problems))
	var classes := catalog.load_from(TalentCatalog.DIRECTORY, TalentSchema.CLASS)
	check(catalog.problems.is_empty(), "classes: %s" % "\n".join(catalog.problems))
	problems = TalentCatalog.find_problems(classes)
	check(problems.is_empty(), "classes: %s" % "\n".join(problems))
