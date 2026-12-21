use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum Role {
    Ketua,
    WakilKetua,
    Sekretaris,
    Bendahara,
    Koordinator,
    Anggota,
}

impl Role {
    pub fn parse(value: &str) -> Option<Self> {
        match value.trim().to_lowercase().replace(' ', "_").as_str() {
            "ketua" => Some(Self::Ketua),
            "wakil_ketua" => Some(Self::WakilKetua),
            "sekretaris" => Some(Self::Sekretaris),
            "bendahara" => Some(Self::Bendahara),
            "koordinator" => Some(Self::Koordinator),
            "anggota" => Some(Self::Anggota),
            _ => None,
        }
    }

    pub fn label(&self) -> &'static str {
        match self {
            Self::Ketua => "Ketua",
            Self::WakilKetua => "Wakil Ketua",
            Self::Sekretaris => "Sekretaris",
            Self::Bendahara => "Bendahara",
            Self::Koordinator => "Koordinator",
            Self::Anggota => "Anggota",
        }
    }

    pub fn can_edit_schedule(&self) -> bool {
        matches!(self, Self::Ketua | Self::Koordinator)
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Member {
    pub id: String,
    pub name: String,
    pub role: Role,
    #[serde(default)]
    pub division: String,
    /// Editor keuangan yang dipilih Bendahara.
    #[serde(default)]
    pub finance_editor: bool,
}

impl Member {
    pub fn has_finance_permission(&self) -> bool {
        self.role == Role::Bendahara || self.finance_editor
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Position {
    pub id: String,
    pub title: String,
    pub role: Role,
    #[serde(default)]
    pub division: String,
    #[serde(default)]
    pub member_id: Option<String>,
    #[serde(default)]
    pub parent_id: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Schedule {
    pub id: String,
    pub title: String,
    pub date: String,
    pub start_hour: u32,
    pub duration_hours: u32,
    #[serde(default)]
    pub division: String,
    #[serde(default)]
    pub member_ids: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Task {
    pub id: String,
    pub title: String,
    pub assignee_id: String,
    pub due_date: String,
    #[serde(default = "default_priority")]
    pub priority: String,
    #[serde(default = "default_status")]
    pub status: String,
    #[serde(default)]
    pub division: String,
}

fn default_priority() -> String {
    "sedang".to_string()
}

fn default_status() -> String {
    "belum_mulai".to_string()
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Transaction {
    pub id: String,
    pub title: String,
    pub category: String,
    pub amount: i64,
    pub is_income: bool,
    pub date: String,
    #[serde(default)]
    pub division: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DivisionBudget {
    pub division: String,
    pub limit_amount: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum ProposalStatus {
    MenungguPersetujuan,
    Disetujui,
    Ditolak,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Proposal {
    pub id: String,
    pub kind: String,
    pub title: String,
    pub payload: serde_json::Value,
    pub requested_by: String,
    pub status: ProposalStatus,
    pub created_at_unix: i64,
    #[serde(default)]
    pub decided_by: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct StoreData {
    #[serde(default)]
    pub committee_name: String,
    #[serde(default)]
    pub event_name: String,
    #[serde(default)]
    pub members: Vec<Member>,
    #[serde(default)]
    pub positions: Vec<Position>,
    #[serde(default)]
    pub schedules: Vec<Schedule>,
    #[serde(default)]
    pub tasks: Vec<Task>,
    #[serde(default)]
    pub transactions: Vec<Transaction>,
    #[serde(default)]
    pub budgets: Vec<DivisionBudget>,
    #[serde(default)]
    pub proposals: Vec<Proposal>,
    /// Hash Argon2id password keuangan. Password asli tidak disimpan.
    #[serde(default)]
    pub finance_password_hash: Option<String>,
    #[serde(default)]
    pub next_id: u64,
}

impl StoreData {
    pub fn next_id(&mut self, prefix: &str) -> String {
        self.next_id += 1;
        format!("{prefix}-{}", self.next_id)
    }

    pub fn member(&self, id: &str) -> Option<&Member> {
        self.members.iter().find(|member| member.id == id)
    }

    pub fn member_mut(&mut self, id: &str) -> Option<&mut Member> {
        self.members.iter_mut().find(|member| member.id == id)
    }

    pub fn treasurer(&self) -> Option<&Member> {
        self.members
            .iter()
            .find(|member| member.role == Role::Bendahara)
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FinanceSession {
    pub user_id: String,
    pub expires_at_unix: i64,
}

#[derive(Debug, Clone)]
pub struct Caller {
    pub id: String,
    pub name: String,
    pub role: Role,
}
