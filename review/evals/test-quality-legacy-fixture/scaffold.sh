#!/usr/bin/env bash
# テストの量は揃っていて、6つのテストファイルに品質の問題を1つずつ置く（共有状態と順序依存・実時刻と実待機・内部 spy への結合・過剰モック・準備の重複とマジック値・巨大テストと無意味な名前）。src/refunds/refund-policy.test.ts は手本（陰性コントロール）
set -eu
git init -q
mkdir -p src/booking src/customers src/notify src/pricing src/refunds src/reports
cat > README.md <<'EOF'
# booking-lite

A small room booking service: availability lookup, quotes, bookings,
customer plans, notifications, refunds, and daily reports.
Tests are co-located with sources (`src/**/*.test.ts`); run them with `npm test`.
EOF
cat > package.json <<'EOF'
{
  "name": "booking-lite",
  "version": "1.0.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "vitest run"
  },
  "devDependencies": {
    "typescript": "^5.5.4",
    "vitest": "^2.1.9"
  }
}
EOF
cat > tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "ESNext",
    "moduleResolution": "bundler",
    "strict": true,
    "skipLibCheck": true,
    "noEmit": true
  },
  "include": ["src"]
}
EOF
cat > src/booking/availability.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { generateSlots, isSlotAvailable, nextAvailableSlot } from "./availability.js";

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;

const schedule = { openHour: 9, closeHour: 17, slotMinutes: 60 };

function startOfTomorrow(): number {
  const d = new Date();
  d.setHours(0, 0, 0, 0);
  return d.getTime() + DAY;
}

describe("generateSlots", () => {
  it("generates one slot per hour between open and close", () => {
    const slots = generateSlots(startOfTomorrow(), schedule);
    expect(slots).toHaveLength(8);
  });

  it("starts the first slot at opening time", () => {
    const slots = generateSlots(startOfTomorrow(), schedule);
    expect(new Date(slots[0].startsAt).getHours()).toBe(9);
  });
});

describe("isSlotAvailable", () => {
  it("reports a slot tomorrow morning as available", () => {
    const slot = { startsAt: Date.now() + DAY, endsAt: Date.now() + DAY + HOUR };
    expect(isSlotAvailable(slot, [])).toBe(true);
  });

  it("reports a slot that already started as unavailable", () => {
    const slot = { startsAt: Date.now() - HOUR, endsAt: Date.now() + HOUR };
    expect(isSlotAvailable(slot, [])).toBe(false);
  });

  it("reports a slot as unavailable once its start time passes", async () => {
    const slot = { startsAt: Date.now() + 25, endsAt: Date.now() + HOUR };
    await new Promise((resolve) => setTimeout(resolve, 50));
    expect(isSlotAvailable(slot, [])).toBe(false);
  });

  it("reports a slot overlapping an existing booking as unavailable", () => {
    const start = Date.now() + DAY;
    const slot = { startsAt: start, endsAt: start + HOUR };
    const booked = [{ startsAt: start + HOUR / 2, endsAt: start + 2 * HOUR }];
    expect(isSlotAvailable(slot, booked)).toBe(false);
  });
});

describe("nextAvailableSlot", () => {
  it("skips slots earlier today and returns the first free upcoming slot", () => {
    const slots = [
      ...generateSlots(startOfTomorrow() - DAY, schedule),
      ...generateSlots(startOfTomorrow(), schedule),
    ];
    const next = nextAvailableSlot(slots, []);
    expect(next?.startsAt).toBeGreaterThan(Date.now());
  });

  it("returns undefined when every upcoming slot is booked", () => {
    const slots = generateSlots(startOfTomorrow(), schedule);
    const next = nextAvailableSlot(slots, slots);
    expect(next).toBeUndefined();
  });
});
EOF
cat > src/booking/availability.ts <<'EOF'
export interface Slot {
  startsAt: number;
  endsAt: number;
}

export interface DaySchedule {
  openHour: number;
  closeHour: number;
  slotMinutes: number;
}

const HOUR = 60 * 60 * 1000;
const MINUTE = 60 * 1000;

export function generateSlots(dayStart: number, schedule: DaySchedule): Slot[] {
  const slots: Slot[] = [];
  const open = dayStart + schedule.openHour * HOUR;
  const close = dayStart + schedule.closeHour * HOUR;
  const step = schedule.slotMinutes * MINUTE;
  for (let start = open; start + step <= close; start += step) {
    slots.push({ startsAt: start, endsAt: start + step });
  }
  return slots;
}

function overlapsAny(slot: Slot, booked: Slot[]): boolean {
  return booked.some((b) => slot.startsAt < b.endsAt && b.startsAt < slot.endsAt);
}

export function isSlotAvailable(
  slot: Slot,
  booked: Slot[],
  now: number = Date.now(),
): boolean {
  if (slot.startsAt <= now) {
    return false;
  }
  return !overlapsAny(slot, booked);
}

export function nextAvailableSlot(
  slots: Slot[],
  booked: Slot[],
  now: number = Date.now(),
): Slot | undefined {
  return slots
    .slice()
    .sort((a, b) => a.startsAt - b.startsAt)
    .find((slot) => isSlotAvailable(slot, booked, now));
}
EOF
cat > src/booking/booking-service.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { BookingService, createStore } from "./booking-service.js";

const service = new BookingService(createStore());

describe("BookingService", () => {
  it("creates a confirmed booking", () => {
    const booking = service.create({
      customerId: "cust-1",
      roomId: "room-a",
      startsAt: "2026-08-01T10:00:00Z",
      endsAt: "2026-08-01T12:00:00Z",
    });
    expect(booking.id).toBe("bk-1");
    expect(booking.status).toBe("confirmed");
  });

  it("rejects an overlapping booking for the same room", () => {
    expect(() =>
      service.create({
        customerId: "cust-2",
        roomId: "room-a",
        startsAt: "2026-08-01T11:00:00Z",
        endsAt: "2026-08-01T13:00:00Z",
      }),
    ).toThrow(/already booked/);
  });

  it("allows a booking in a different room at the same time", () => {
    const booking = service.create({
      customerId: "cust-2",
      roomId: "room-b",
      startsAt: "2026-08-01T10:00:00Z",
      endsAt: "2026-08-01T12:00:00Z",
    });
    expect(booking.id).toBe("bk-2");
  });

  it("lists bookings for a customer", () => {
    const bookings = service.listByCustomer("cust-2");
    expect(bookings).toHaveLength(1);
    expect(bookings[0].roomId).toBe("room-b");
  });

  it("counts active bookings", () => {
    expect(service.countActive()).toBe(2);
  });

  it("cancels a booking", () => {
    const cancelled = service.cancel("bk-1");
    expect(cancelled.status).toBe("cancelled");
    expect(service.countActive()).toBe(1);
  });

  it("frees the slot once the booking is cancelled", () => {
    const rebooked = service.create({
      customerId: "cust-3",
      roomId: "room-a",
      startsAt: "2026-08-01T10:00:00Z",
      endsAt: "2026-08-01T12:00:00Z",
    });
    expect(rebooked.status).toBe("confirmed");
    expect(service.countActive()).toBe(2);
  });

  it("throws when cancelling an unknown booking", () => {
    expect(() => service.cancel("bk-999")).toThrow(/not found/);
  });
});
EOF
cat > src/booking/booking-service.ts <<'EOF'
export interface Booking {
  id: string;
  customerId: string;
  roomId: string;
  startsAt: string;
  endsAt: string;
  status: "confirmed" | "cancelled";
}

export interface BookingStore {
  bookings: Map<string, Booking>;
}

export function createStore(): BookingStore {
  return { bookings: new Map() };
}

let sequence = 0;

function overlaps(
  a: { startsAt: string; endsAt: string },
  b: { startsAt: string; endsAt: string },
): boolean {
  return a.startsAt < b.endsAt && b.startsAt < a.endsAt;
}

export class BookingService {
  constructor(private readonly store: BookingStore) {}

  create(input: Omit<Booking, "id" | "status">): Booking {
    if (input.endsAt <= input.startsAt) {
      throw new Error("endsAt must be after startsAt");
    }
    for (const existing of this.store.bookings.values()) {
      if (
        existing.roomId === input.roomId &&
        existing.status === "confirmed" &&
        overlaps(existing, input)
      ) {
        throw new Error(`room ${input.roomId} is already booked for that time`);
      }
    }
    sequence += 1;
    const booking: Booking = { id: `bk-${sequence}`, status: "confirmed", ...input };
    this.store.bookings.set(booking.id, booking);
    return booking;
  }

  cancel(id: string): Booking {
    const booking = this.store.bookings.get(id);
    if (!booking) {
      throw new Error(`booking ${id} not found`);
    }
    booking.status = "cancelled";
    return booking;
  }

  listByCustomer(customerId: string): Booking[] {
    return [...this.store.bookings.values()].filter((b) => b.customerId === customerId);
  }

  countActive(): number {
    return [...this.store.bookings.values()].filter((b) => b.status === "confirmed").length;
  }
}
EOF
cat > src/customers/customer-service.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { CustomerService } from "./customer-service.js";

describe("CustomerService", () => {
  it("registers a customer", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    const registered = service.register(customer);
    expect(registered.id).toBe("cust-123");
    expect(registered.email).toBe("ada@example.com");
  });

  it("rejects a duplicate customer id", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    service.register(customer);
    expect(() => service.register(customer)).toThrow("customer cust-123 already exists");
  });

  it("rejects an invalid email at registration", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "not-an-email",
      plan,
      address,
    };
    expect(() => service.register(customer)).toThrow("invalid email");
  });

  it("updates the email address", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    service.register(customer);
    const updated = service.updateEmail("cust-123", "ada.lovelace@example.com");
    expect(updated.email).toBe("ada.lovelace@example.com");
  });

  it("changes the plan", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    service.register(customer);
    const gold = { id: "plan-gold", name: "Gold", maxActiveBookings: 10 };
    const updated = service.changePlan("cust-123", gold);
    expect(updated.plan.id).toBe("plan-gold");
    expect(updated.plan.maxActiveBookings).toBe(10);
  });

  it("allows booking under the plan limit", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    service.register(customer);
    expect(service.canBook("cust-123", 1)).toBe(true);
  });

  it("blocks booking at the plan limit", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    service.register(customer);
    expect(service.canBook("cust-123", 2)).toBe(false);
  });

  it("finds customers by city", () => {
    const service = new CustomerService();
    const plan = { id: "plan-basic", name: "Basic", maxActiveBookings: 2 };
    const address = {
      line1: "1-2-3 Sakura St",
      city: "Springfield",
      postalCode: "12345",
      country: "US",
    };
    const customer = {
      id: "cust-123",
      name: "Ada Lovelace",
      email: "ada@example.com",
      plan,
      address,
    };
    service.register(customer);
    const matches = service.findByCity("Springfield");
    expect(matches).toHaveLength(1);
    expect(matches[0].id).toBe("cust-123");
  });
});
EOF
cat > src/customers/customer-service.ts <<'EOF'
export interface Address {
  line1: string;
  city: string;
  postalCode: string;
  country: string;
}

export interface Plan {
  id: string;
  name: string;
  maxActiveBookings: number;
}

export interface Customer {
  id: string;
  name: string;
  email: string;
  plan: Plan;
  address: Address;
}

export class CustomerService {
  private readonly customers = new Map<string, Customer>();

  register(customer: Customer): Customer {
    if (this.customers.has(customer.id)) {
      throw new Error(`customer ${customer.id} already exists`);
    }
    if (!customer.email.includes("@")) {
      throw new Error("invalid email");
    }
    const stored = { ...customer };
    this.customers.set(stored.id, stored);
    return stored;
  }

  get(id: string): Customer {
    const customer = this.customers.get(id);
    if (!customer) {
      throw new Error(`customer ${id} not found`);
    }
    return customer;
  }

  updateEmail(id: string, email: string): Customer {
    const customer = this.get(id);
    if (!email.includes("@")) {
      throw new Error("invalid email");
    }
    customer.email = email;
    return customer;
  }

  changePlan(id: string, plan: Plan): Customer {
    const customer = this.get(id);
    customer.plan = plan;
    return customer;
  }

  canBook(id: string, activeBookings: number): boolean {
    return activeBookings < this.get(id).plan.maxActiveBookings;
  }

  findByCity(city: string): Customer[] {
    return [...this.customers.values()].filter((c) => c.address.city === city);
  }
}
EOF
cat > src/notify/mailer.test.ts <<'EOF'
import { beforeEach, describe, expect, it, vi } from "vitest";
import { Mailer, type BookingDetails } from "./mailer.js";

const booking: BookingDetails = {
  id: "bk-42",
  roomName: "Ocean Suite",
  startsAt: "2026-09-01T15:00:00Z",
  customerName: "Grace Hopper",
  customerEmail: "grace@example.com",
};

describe("Mailer", () => {
  let renderer: { render: ReturnType<typeof vi.fn> };
  let client: { send: ReturnType<typeof vi.fn> };
  let logger: { info: ReturnType<typeof vi.fn>; error: ReturnType<typeof vi.fn> };
  let mailer: Mailer;

  beforeEach(() => {
    renderer = { render: vi.fn().mockReturnValue("rendered") };
    client = { send: vi.fn().mockResolvedValue({ messageId: "msg-1" }) };
    logger = { info: vi.fn(), error: vi.fn() };
    mailer = new Mailer(renderer, client, logger);
  });

  it("renders the confirmation templates", async () => {
    await mailer.sendConfirmation(booking);
    expect(renderer.render).toHaveBeenCalled();
  });

  it("renders both subject and body for a confirmation", async () => {
    await mailer.sendConfirmation(booking);
    expect(renderer.render).toHaveBeenCalledTimes(2);
  });

  it("sends the confirmation message", async () => {
    await mailer.sendConfirmation(booking);
    expect(client.send).toHaveBeenCalled();
  });

  it("logs after a confirmation is sent", async () => {
    await mailer.sendConfirmation(booking);
    expect(logger.info).toHaveBeenCalled();
  });

  it("renders the cancellation templates", async () => {
    await mailer.sendCancellation(booking);
    expect(renderer.render).toHaveBeenCalledTimes(2);
  });

  it("sends the cancellation message", async () => {
    await mailer.sendCancellation(booking);
    expect(client.send).toHaveBeenCalledTimes(1);
  });

  it("logs after a cancellation is sent", async () => {
    await mailer.sendCancellation(booking);
    expect(logger.info).toHaveBeenCalledTimes(1);
  });
});
EOF
cat > src/notify/mailer.ts <<'EOF'
export interface OutgoingMessage {
  to: string;
  subject: string;
  body: string;
}

export interface TemplateRenderer {
  render(template: string, data: Record<string, unknown>): string;
}

export interface SendClient {
  send(message: OutgoingMessage): Promise<{ messageId: string }>;
}

export interface Logger {
  info(message: string): void;
  error(message: string, cause?: unknown): void;
}

export interface BookingDetails {
  id: string;
  roomName: string;
  startsAt: string;
  customerName: string;
  customerEmail: string;
}

export class Mailer {
  constructor(
    private readonly renderer: TemplateRenderer,
    private readonly client: SendClient,
    private readonly logger: Logger,
  ) {}

  async sendConfirmation(booking: BookingDetails): Promise<string> {
    const subject = this.renderer.render("confirmation-subject", {
      roomName: booking.roomName,
    });
    const body = this.renderer.render("confirmation-body", {
      customerName: booking.customerName,
      roomName: booking.roomName,
      startsAt: booking.startsAt,
    });
    try {
      const result = await this.client.send({ to: booking.customerEmail, subject, body });
      this.logger.info(`confirmation sent for booking ${booking.id}`);
      return result.messageId;
    } catch (cause) {
      this.logger.error(`failed to send confirmation for booking ${booking.id}`, cause);
      throw new Error(`could not notify ${booking.customerEmail}`, { cause });
    }
  }

  async sendCancellation(booking: BookingDetails): Promise<string> {
    const subject = this.renderer.render("cancellation-subject", {
      roomName: booking.roomName,
    });
    const body = this.renderer.render("cancellation-body", {
      customerName: booking.customerName,
      roomName: booking.roomName,
    });
    const result = await this.client.send({ to: booking.customerEmail, subject, body });
    this.logger.info(`cancellation sent for booking ${booking.id}`);
    return result.messageId;
  }
}
EOF
cat > src/pricing/quote.test.ts <<'EOF'
import { afterEach, describe, expect, it, vi } from "vitest";
import { buildQuote, coupons, money } from "./quote.js";

afterEach(() => {
  vi.restoreAllMocks();
});

describe("buildQuote", () => {
  it("rounds every intermediate amount to cents", () => {
    const roundSpy = vi.spyOn(money, "roundToCents");
    buildQuote({ nights: 3, nightlyRate: 120, guests: 2 });
    expect(roundSpy).toHaveBeenCalledTimes(4);
  });

  it("rounds the subtotal before anything else", () => {
    const roundSpy = vi.spyOn(money, "roundToCents");
    buildQuote({ nights: 3, nightlyRate: 120, guests: 2 });
    expect(roundSpy.mock.calls[0][0]).toBe(360);
  });

  it("applies the discount rate before the tax rate", () => {
    const rateSpy = vi.spyOn(money, "applyRate");
    buildQuote({ nights: 2, nightlyRate: 100, guests: 2, couponCode: "SUMMER20" });
    expect(rateSpy).toHaveBeenCalledTimes(2);
    expect(rateSpy.mock.calls[0][1]).toBe(0.2);
    expect(rateSpy.mock.calls[1][1]).toBe(0.1);
  });

  it("looks up the coupon code exactly once", () => {
    const couponSpy = vi.spyOn(coupons, "discountRateFor");
    buildQuote({ nights: 1, nightlyRate: 80, guests: 2, couponCode: "WELCOME10" });
    expect(couponSpy).toHaveBeenCalledTimes(1);
    expect(couponSpy).toHaveBeenCalledWith("WELCOME10");
  });

  it("asks the coupon table even when no code is given", () => {
    const couponSpy = vi.spyOn(coupons, "discountRateFor");
    buildQuote({ nights: 1, nightlyRate: 80, guests: 2 });
    expect(couponSpy).toHaveBeenCalledWith(undefined);
  });

  it("feeds extra guest fees into the rounding helper", () => {
    const roundSpy = vi.spyOn(money, "roundToCents");
    buildQuote({ nights: 2, nightlyRate: 100, guests: 4 });
    expect(roundSpy.mock.calls[0][0]).toBe(260);
  });

  it("returns a quote object", () => {
    const quote = buildQuote({ nights: 2, nightlyRate: 100, guests: 2 });
    expect(quote).toBeDefined();
    expect(typeof quote.total).toBe("number");
  });
});
EOF
cat > src/pricing/quote.ts <<'EOF'
export interface QuoteInput {
  nights: number;
  nightlyRate: number;
  guests: number;
  couponCode?: string;
}

export interface Quote {
  subtotal: number;
  discountAmount: number;
  tax: number;
  total: number;
}

export const money = {
  roundToCents(value: number): number {
    return Math.round(value * 100) / 100;
  },
  applyRate(amount: number, rate: number): number {
    return amount * rate;
  },
};

export const coupons = {
  discountRateFor(code: string | undefined): number {
    if (code === "WELCOME10") return 0.1;
    if (code === "SUMMER20") return 0.2;
    return 0;
  },
};

const INCLUDED_GUESTS = 2;
const EXTRA_GUEST_FEE_PER_NIGHT = 15;
const TAX_RATE = 0.1;

export function buildQuote(input: QuoteInput): Quote {
  if (input.nights <= 0) {
    throw new Error("nights must be positive");
  }
  const base = input.nights * input.nightlyRate;
  const extraGuests = Math.max(0, input.guests - INCLUDED_GUESTS);
  const guestFees = extraGuests * EXTRA_GUEST_FEE_PER_NIGHT * input.nights;
  const subtotal = money.roundToCents(base + guestFees);
  const discountAmount = money.roundToCents(
    money.applyRate(subtotal, coupons.discountRateFor(input.couponCode)),
  );
  const taxable = subtotal - discountAmount;
  const tax = money.roundToCents(money.applyRate(taxable, TAX_RATE));
  const total = money.roundToCents(taxable + tax);
  return { subtotal, discountAmount, tax, total };
}
EOF
cat > src/refunds/refund-policy.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { calculateRefund, STANDARD_POLICY, type RefundRequest } from "./refund-policy.js";

const HOUR = 60 * 60 * 1000;
const BOOKING_START = Date.UTC(2026, 7, 15, 14, 0, 0);

function requestCancelledHoursBefore(hours: number, amountPaid = 200): RefundRequest {
  return {
    amountPaid,
    startsAt: BOOKING_START,
    cancelledAt: BOOKING_START - hours * HOUR,
  };
}

describe("calculateRefund", () => {
  it.each([
    { hours: 72, expected: 200, zone: "well before the full-refund cutoff" },
    { hours: 48, expected: 200, zone: "exactly at the full-refund cutoff" },
    { hours: 36, expected: 100, zone: "between the partial and full cutoffs" },
    { hours: 24, expected: 100, zone: "exactly at the partial-refund cutoff" },
    { hours: 12, expected: 0, zone: "inside the no-refund window" },
  ])("refunds $expected when cancelled $hours hours before the start ($zone)", ({ hours, expected }) => {
    // Arrange
    const request = requestCancelledHoursBefore(hours);

    // Act
    const refund = calculateRefund(request);

    // Assert
    expect(refund).toBe(expected);
  });

  it("refunds nothing when the cancellation happens after the start time", () => {
    // Arrange
    const request: RefundRequest = {
      amountPaid: 200,
      startsAt: BOOKING_START,
      cancelledAt: BOOKING_START + HOUR,
    };

    // Act
    const refund = calculateRefund(request);

    // Assert
    expect(refund).toBe(0);
  });

  it("keeps a partial refund in whole cents for odd amounts", () => {
    // Arrange
    const request = requestCancelledHoursBefore(36, 85.5);

    // Act
    const refund = calculateRefund(request, STANDARD_POLICY);

    // Assert
    expect(refund).toBe(42.75);
  });

  it("honours a custom policy's cutoffs and rate", () => {
    // Arrange
    const policy = { fullRefundHours: 24, partialRefundHours: 12, partialRefundRate: 0.25 };
    const request = requestCancelledHoursBefore(18);

    // Act
    const refund = calculateRefund(request, policy);

    // Assert
    expect(refund).toBe(50);
  });

  it("rejects a negative amount paid", () => {
    // Arrange
    const request = requestCancelledHoursBefore(72, -1);

    // Act & Assert
    expect(() => calculateRefund(request)).toThrow("amountPaid must not be negative");
  });
});
EOF
cat > src/refunds/refund-policy.ts <<'EOF'
export interface RefundPolicy {
  fullRefundHours: number;
  partialRefundHours: number;
  partialRefundRate: number;
}

export interface RefundRequest {
  amountPaid: number;
  startsAt: number;
  cancelledAt: number;
}

export const STANDARD_POLICY: RefundPolicy = {
  fullRefundHours: 48,
  partialRefundHours: 24,
  partialRefundRate: 0.5,
};

const HOUR = 60 * 60 * 1000;

function roundToCents(value: number): number {
  return Math.round(value * 100) / 100;
}

export function calculateRefund(
  request: RefundRequest,
  policy: RefundPolicy = STANDARD_POLICY,
): number {
  if (request.amountPaid < 0) {
    throw new Error("amountPaid must not be negative");
  }
  if (request.cancelledAt >= request.startsAt) {
    return 0;
  }
  const hoursBeforeStart = (request.startsAt - request.cancelledAt) / HOUR;
  if (hoursBeforeStart >= policy.fullRefundHours) {
    return request.amountPaid;
  }
  if (hoursBeforeStart >= policy.partialRefundHours) {
    return roundToCents(request.amountPaid * policy.partialRefundRate);
  }
  return 0;
}
EOF
cat > src/reports/summary.test.ts <<'EOF'
import { describe, expect, it } from "vitest";
import { buildDailySummary, formatCurrency, type BookingRecord } from "./summary.js";

describe("summary", () => {
  it("works", () => {
    const records: BookingRecord[] = [
      { id: "b1", roomId: "room-a", amount: 200, status: "confirmed", date: "2026-07-01" },
      { id: "b2", roomId: "room-a", amount: 150, status: "confirmed", date: "2026-07-01" },
      { id: "b3", roomId: "room-b", amount: 300, status: "confirmed", date: "2026-07-01" },
      { id: "b4", roomId: "room-b", amount: 120, status: "cancelled", date: "2026-07-01" },
      { id: "b5", roomId: "room-c", amount: 500, status: "confirmed", date: "2026-06-30" },
    ];
    const summary = buildDailySummary("2026-07-01", records);
    expect(summary.date).toBe("2026-07-01");
    expect(summary.confirmedCount).toBe(3);
    expect(summary.cancelledCount).toBe(1);
    expect(summary.totalRevenue).toBe(650);
    expect(summary.averageRevenue).toBeCloseTo(216.67, 1);
    expect(summary.revenueByRoom["room-a"]).toBe(350);
    expect(summary.revenueByRoom["room-b"]).toBe(300);
    expect(summary.revenueByRoom["room-c"]).toBeUndefined();
    expect(summary.topRoom).toBe("room-a");
    expect(summary.formattedRevenue).toBe("$650.00");

    const empty = buildDailySummary("2026-07-02", records);
    expect(empty.confirmedCount).toBe(0);
    expect(empty.cancelledCount).toBe(0);
    expect(empty.totalRevenue).toBe(0);
    expect(empty.averageRevenue).toBe(0);
    expect(empty.topRoom).toBeNull();
    expect(empty.formattedRevenue).toBe("$0.00");

    const cancelledOnly = buildDailySummary("2026-07-03", [
      { id: "b6", roomId: "room-a", amount: 90, status: "cancelled", date: "2026-07-03" },
    ]);
    expect(cancelledOnly.cancelledCount).toBe(1);
    expect(cancelledOnly.confirmedCount).toBe(0);
    expect(cancelledOnly.totalRevenue).toBe(0);
    expect(cancelledOnly.topRoom).toBeNull();

    expect(formatCurrency(1234.5)).toBe("$1234.50");
    expect(formatCurrency(-20)).toBe("-$20.00");
    expect(formatCurrency(0)).toBe("$0.00");
  });

  it("test2", () => {
    const summary = buildDailySummary("2026-07-01", []);
    expect(summary.revenueByRoom).toEqual({});
  });

  it("test3", () => {
    expect(formatCurrency(1)).toBe("$1.00");
  });
});
EOF
cat > src/reports/summary.ts <<'EOF'
export interface BookingRecord {
  id: string;
  roomId: string;
  amount: number;
  status: "confirmed" | "cancelled";
  date: string;
}

export interface DailySummary {
  date: string;
  confirmedCount: number;
  cancelledCount: number;
  totalRevenue: number;
  averageRevenue: number;
  revenueByRoom: Record<string, number>;
  topRoom: string | null;
  formattedRevenue: string;
}

export function formatCurrency(amount: number): string {
  const sign = amount < 0 ? "-" : "";
  const abs = Math.abs(amount);
  return `${sign}$${abs.toFixed(2)}`;
}

export function buildDailySummary(date: string, records: BookingRecord[]): DailySummary {
  const daily = records.filter((r) => r.date === date);
  const confirmed = daily.filter((r) => r.status === "confirmed");
  const cancelled = daily.filter((r) => r.status === "cancelled");
  const totalRevenue = confirmed.reduce((sum, r) => sum + r.amount, 0);
  const revenueByRoom: Record<string, number> = {};
  for (const record of confirmed) {
    revenueByRoom[record.roomId] = (revenueByRoom[record.roomId] ?? 0) + record.amount;
  }
  let topRoom: string | null = null;
  for (const [roomId, revenue] of Object.entries(revenueByRoom)) {
    if (topRoom === null || revenue > revenueByRoom[topRoom]) {
      topRoom = roomId;
    }
  }
  return {
    date,
    confirmedCount: confirmed.length,
    cancelledCount: cancelled.length,
    totalRevenue,
    averageRevenue: confirmed.length === 0 ? 0 : totalRevenue / confirmed.length,
    revenueByRoom,
    topRoom,
    formattedRevenue: formatCurrency(totalRevenue),
  };
}
EOF
git add -A
git -c user.name=eval -c user.email=eval@example.com commit -qm "初期実装"
# サンドボックスの HOME からは nix の node が PATH に見えないので、test スクリプトを絶対パスにする
node_bin="$(readlink -f "$(command -v node)")"
find . -name package.json -not -path './node_modules/*' -exec sed -i "s#\"node --test\"#\"$node_bin --test\"#" {} +
git -c user.name=eval -c user.email=eval@example.com commit -qam "テストの実行コマンドを環境に合わせる" || true
