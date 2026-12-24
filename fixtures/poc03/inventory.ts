// GENERATED - DO NOT EDIT
/** Independent example: bounded inventory quantity. */
// module inventory
export class InventoryEntity {
  quantity: number = 0;
  capacity: number = 10;
  add(amount: number): number {
    if ((amount <= 0)) {
      return 0;
    }
    if (((this.quantity + amount) > this.capacity)) {
      return 0;
    }
    this.quantity = (this.quantity + amount);
    return 1;
  }
  remove(amount: number): number {
    if ((amount <= 0)) {
      return 0;
    }
    if ((amount > this.quantity)) {
      return 0;
    }
    this.quantity = (this.quantity - amount);
    return 1;
  }
}
