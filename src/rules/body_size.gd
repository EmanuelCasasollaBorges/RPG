class_name BodySize
## Tamanhos das criaturas, do menor para o maior, e o espaço que ocupam.

const TINY := "tiny"
const SMALL := "small"
const MEDIUM := "medium"
const LARGE := "large"
const HUGE := "huge"

const ALL: Array[String] = [TINY, SMALL, MEDIUM, LARGE, HUGE]


## Lado, em casas, do espaço que a criatura ocupa.
static func get_cells(size: String) -> int:
	match size:
		LARGE:
			return 2
		HUGE:
			return 3
	return 1


## Quantos tamanhos `size` está acima de `other`. Negativo, se for menor.
static func compare(size: String, other: String) -> int:
	return ALL.find(size) - ALL.find(other)
