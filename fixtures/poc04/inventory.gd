# GENERATED - DO NOT EDIT
# Lira IR v1 | module: inventory
extends RefCounted

## Independent example: bounded inventory quantity.
var quantity: int = 0
var capacity: int = 10

## Independent example: bounded inventory quantity.
func add(amount: int) -> int:
	if (amount <= 0):
		return 0
	if ((self.quantity + amount) > self.capacity):
		return 0
	self.quantity = (self.quantity + amount)
	return 1

## Independent example: bounded inventory quantity.
func remove(amount: int) -> int:
	if (amount <= 0):
		return 0
	if (amount > self.quantity):
		return 0
	self.quantity = (self.quantity - amount)
	return 1
