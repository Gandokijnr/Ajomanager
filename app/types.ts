export type Profile = {
  id: string;
  full_name: string;
  phone: string;
  email: string | null;
  role: 'admin' | 'member';
  contribution_amount: number;
  opening_balance: number;
  status: 'active' | 'inactive';
  created_at: string;
};

export type Contribution = {
  id: string;
  member_id: string;
  amount: number;
  type: 'payment' | 'opening' | 'adjustment';
  note: string;
  created_by: string | null;
  turn_id?: string | null;
  created_at: string;
};

export type PaymentNotification = {
  id: string;
  member_id: string;
  amount: number;
  payment_date: string;
  reference: string;
  receipt_path: string;
  status: 'pending' | 'confirmed' | 'rejected';
  reviewed_by: string | null;
  reviewed_at: string | null;
  created_at: string;
  turn_id?: string | null;
};

export type GroupSettings = {
  id: number;
  bank_name: string;
  account_name: string;
  account_number: string;
  updated_at: string;
};

export type AjoCycle = {
  id: string;
  payout_amount: number;
  frequency: 'monthly' | 'yearly';
  starts_on: string;
  status: 'active' | 'completed';
  created_by: string;
  created_at: string;
};

export type AjoTurn = {
  id: string;
  cycle_id: string;
  member_id: string;
  member_name: string;
  position: number;
  payout_date: string;
  status: 'queued' | 'paid';
  paid_at: string | null;
  paid_by: string | null;
  admin_note: string;
  created_at: string;
};

export type LoanSettings = {
  id: number;
  monthly_interest_rate: number;
  allowed_terms_months: number[];
  updated_at: string;
};

export type LoanApplication = {
  id: string;
  member_id: string;
  principal: number;
  monthly_interest_rate: number;
  term_months: number;
  interest_amount: number;
  total_repayment: number;
  monthly_installment: number;
  status: 'pending' | 'approved' | 'declined' | 'disbursed';
  member_note: string;
  admin_note: string;
  reviewed_by: string | null;
  reviewed_at: string | null;
  disbursed_at: string | null;
  created_at: string;
};
