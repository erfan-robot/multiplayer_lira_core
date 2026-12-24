// GENERATED - DO NOT EDIT
// module inventory
/** Independent example: bounded inventory quantity. */
export class InventoryEntity {
  quantity: number = 0;
  capacity: number = 10;
  /** Independent example: bounded inventory quantity. */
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
  /** Independent example: bounded inventory quantity. */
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
