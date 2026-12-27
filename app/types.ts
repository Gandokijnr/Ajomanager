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
};

export type GroupSettings = {
  id: number;
  bank_name: string;
  account_name: string;
  account_number: string;
  updated_at: string;
};
