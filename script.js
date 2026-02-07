
const API_BASE = 'http://localhost:5000'; 

function showSection(sectionId) {
    const sections = document.querySelectorAll('.section');
    sections.forEach(section => section.classList.remove('active'));
    document.getElementById(sectionId).classList.add('active');

    document.querySelectorAll('nav button').forEach(btn => btn.classList.remove('active'));

    event.target.classList.add('active');

    if (sectionId === 'customers') loadCustomers();
    else if (sectionId === 'loans') { loadCustomersForSelect(); loadLoans(); }
    else if (sectionId === 'repayments') { loadLoansForSelect(); loadRepayments(); }
}

// Load customers and display
async function loadCustomers() {
    const response = await fetch(`${API_BASE}/customers`);
    const customers = await response.json();
    const list = document.getElementById('customersList');
    list.innerHTML = customers.map(c => `
        <div class="list-item">
            <div>${c.name} - ${c.email}</div>
            <button onclick="deleteCustomer(${c.id})">Delete</button>
        </div>
    `).join('');
}

// Load customers into select for loans
async function loadCustomersForSelect() {
    const response = await fetch(`${API_BASE}/customers`);
    const customers = await response.json();
    const select = document.getElementById('loanCustomer');
    select.innerHTML = '<option value="">Select Customer</option>' + customers.map(c => `<option value="${c.id}">${c.name}</option>`).join('');
}

// Load loans and display
async function loadLoans() {
    const response = await fetch(`${API_BASE}/loans`);
    const loans = await response.json();
    const list = document.getElementById('loansList');
    list.innerHTML = loans.map(l => `
        <div class="list-item">
            <div>$${l.amount} at ${l.interest_rate}% from ${l.start_date} - Balance: <span class="balance-highlight">$${l.balance.toFixed(2)}</span></div>
            <button onclick="deleteLoan(${l.id})">Delete</button>
        </div>
    `).join('');
}

// Load loans into select for repayments
async function loadLoansForSelect() {
    const response = await fetch(`${API_BASE}/loans`);
    const loans = await response.json();
    const select = document.getElementById('repaymentLoan');
    select.innerHTML = '<option value="">Select Loan</option>' + loans.map(l => `<option value="${l.id}">Loan ${l.id} - Balance: ${l.balance}</option>`).join('');
}

// Load repayments and display
async function loadRepayments() {
    const response = await fetch(`${API_BASE}/repayments`);
    const repayments = await response.json();
    const list = document.getElementById('repaymentsList');
    list.innerHTML = repayments.map(r => `
        <div class="list-item">
            <div>Loan ID ${r.loan_id} - ${r.amount} on ${r.date}</div>
        </div>
    `).join('');
}

// Handle customer form submit
document.getElementById('customerForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const formData = new FormData(e.target);
    const data = Object.fromEntries(formData);
    try {
        const response = await fetch(`${API_BASE}/customers`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(data)
        });
        if (response.ok) {
            loadCustomers();
            e.target.reset();
        } else {
            const errorData = await response.json();
            alert('Failed to add customer: ' + errorData.error);
        }
    } catch (err) {
        alert('Error: ' + err.message);
    }
});

// Handle loan form submit
document.getElementById('loanForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const data = {
        customer_id: document.getElementById('loanCustomer').value,
        amount: document.getElementById('loanAmount').value,
        interest_rate: document.getElementById('loanInterestRate').value,
        start_date: document.getElementById('loanStartDate').value
    };
    try {
        const response = await fetch(`${API_BASE}/loans`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(data)
        });
        if (response.ok) {
            loadLoans();
            e.target.reset();
        } else {
            const error = await response.text();
            alert('Failed to add loan: ' + error);
        }
    } catch (err) {
        alert('Error: ' + err.message);
    }
});

// Handle repayment form submit
document.getElementById('repaymentForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const data = {
        loan_id: document.getElementById('repaymentLoan').value,
        amount: document.getElementById('repaymentAmount').value,
        date: document.getElementById('repaymentDate').value
    };
    try {
        const response = await fetch(`${API_BASE}/repayments`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(data)
        });
        if (response.ok) {
            loadRepayments();
            loadLoans(); // Update balances
            e.target.reset();
        } else{
            const error = await response.text();
            alert('Failed to add repayment: ' + error);
        }
    } catch (err) {
        alert('Error: ' + err.message);
    }
});

// Delete customer
async function deleteCustomer(id) {
    await fetch(`${API_BASE}/customers/${id}`, { method: 'DELETE' });
    loadCustomers();
}

// Delete loan
async function deleteLoan(id) {
    await fetch(`${API_BASE}/loans/${id}`, { method: 'DELETE' });
    loadLoans();
}

// Initialize: show customers by default
document.addEventListener('DOMContentLoaded', () => {
    showSection('customers');
});
