-- DATABASE SCHEMA FOR LOAN MANAGEMENT SYSTEM

-- Create Database
CREATE DATABASE IF NOT EXISTS loan_management_system;
USE loan_management_system;

-- Customers Table
CREATE TABLE customers (
    customer_id INT PRIMARY KEY AUTO_INCREMENT,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    phone VARCHAR(20) NOT NULL,
    address TEXT,
    date_of_birth DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_email (email),
    INDEX idx_phone (phone)
);

-- Loan Applications Table
CREATE TABLE loan_applications (
    application_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    loan_amount DECIMAL(12, 2) NOT NULL,
    loan_purpose ENUM('personal', 'business', 'education', 'home', 'auto') NOT NULL,
    term_months INT NOT NULL,
    interest_rate DECIMAL(5, 2) DEFAULT 8.50,
    employment_status VARCHAR(50),
    annual_income DECIMAL(12, 2),
    credit_score INT,
    status ENUM('pending', 'approved', 'rejected', 'cancelled') DEFAULT 'pending',
    application_date DATE NOT NULL,
    reviewed_by INT,
    review_date DATETIME,
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    INDEX idx_status (status),
    INDEX idx_customer (customer_id),
    INDEX idx_application_date (application_date)
);

-- Loans Table
CREATE TABLE loans (
    loan_id INT PRIMARY KEY AUTO_INCREMENT,
    application_id INT NOT NULL,
    customer_id INT NOT NULL,
    loan_amount DECIMAL(12, 2) NOT NULL,
    outstanding_balance DECIMAL(12, 2) NOT NULL,
    interest_rate DECIMAL(5, 2) NOT NULL,
    term_months INT NOT NULL,
    monthly_payment DECIMAL(10, 2) NOT NULL,
    disbursement_date DATE NOT NULL,
    maturity_date DATE NOT NULL,
    status ENUM('active', 'paid', 'defaulted', 'closed') DEFAULT 'active',
    next_payment_date DATE,
    loan_purpose VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (application_id) REFERENCES loan_applications(application_id),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    INDEX idx_status (status),
    INDEX idx_customer (customer_id),
    INDEX idx_disbursement_date (disbursement_date)
);

-- Payments Table
CREATE TABLE payments (
    payment_id INT PRIMARY KEY AUTO_INCREMENT,
    loan_id INT NOT NULL,
    payment_amount DECIMAL(10, 2) NOT NULL,
    principal_amount DECIMAL(10, 2) NOT NULL,
    interest_amount DECIMAL(10, 2) NOT NULL,
    payment_date DATE NOT NULL,
    payment_method ENUM('cash', 'check', 'bank_transfer', 'card', 'online') NOT NULL,
    transaction_reference VARCHAR(100),
    status ENUM('completed', 'pending', 'failed', 'reversed') DEFAULT 'completed',
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id),
    INDEX idx_loan (loan_id),
    INDEX idx_payment_date (payment_date),
    INDEX idx_status (status)
);

-- Payment Schedule Table
CREATE TABLE payment_schedule (
    schedule_id INT PRIMARY KEY AUTO_INCREMENT,
    loan_id INT NOT NULL,
    installment_number INT NOT NULL,
    due_date DATE NOT NULL,
    principal_due DECIMAL(10, 2) NOT NULL,
    interest_due DECIMAL(10, 2) NOT NULL,
    total_due DECIMAL(10, 2) NOT NULL,
    amount_paid DECIMAL(10, 2) DEFAULT 0.00,
    status ENUM('pending', 'paid', 'overdue', 'partially_paid') DEFAULT 'pending',
    paid_date DATE,
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id),
    INDEX idx_loan (loan_id),
    INDEX idx_due_date (due_date),
    INDEX idx_status (status)
);

-- Collateral Table
CREATE TABLE collateral (
    collateral_id INT PRIMARY KEY AUTO_INCREMENT,
    loan_id INT NOT NULL,
    collateral_type VARCHAR(50) NOT NULL,
    description TEXT,
    estimated_value DECIMAL(12, 2) NOT NULL,
    location TEXT,
    documentation TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id),
    INDEX idx_loan (loan_id)
);

-- Audit Log Table
CREATE TABLE audit_log (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    table_name VARCHAR(50) NOT NULL,
    record_id INT NOT NULL,
    action ENUM('INSERT', 'UPDATE', 'DELETE') NOT NULL,
    user_id INT,
    old_values JSON,
    new_values JSON,
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_table_record (table_name, record_id),
    INDEX idx_timestamp (timestamp)
);

-- VIEWS

-- Customer Loan Summary View
CREATE VIEW customer_loan_summary AS
SELECT 
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.email,
    c.phone,
    COUNT(DISTINCT l.loan_id) AS total_loans,
    COALESCE(SUM(l.loan_amount), 0) AS total_borrowed,
    COALESCE(SUM(l.outstanding_balance), 0) AS total_outstanding,
    COUNT(CASE WHEN l.status = 'active' THEN 1 END) AS active_loans
FROM customers c
LEFT JOIN loans l ON c.customer_id = l.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name, c.email, c.phone;

-- Overdue Payments View
CREATE VIEW overdue_payments AS
SELECT 
    ps.schedule_id,
    ps.loan_id,
    l.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.email,
    c.phone,
    ps.due_date,
    ps.total_due,
    ps.amount_paid,
    (ps.total_due - ps.amount_paid) AS amount_overdue,
    DATEDIFF(CURDATE(), ps.due_date) AS days_overdue
FROM payment_schedule ps
JOIN loans l ON ps.loan_id = l.loan_id
JOIN customers c ON l.customer_id = c.customer_id
WHERE ps.status IN ('overdue', 'partially_paid')
    AND ps.due_date < CURDATE()
ORDER BY ps.due_date;

-- Loan Performance View
CREATE VIEW loan_performance AS
SELECT 
    l.loan_id,
    l.customer_id,
    l.loan_amount,
    l.outstanding_balance,
    l.status,
    l.disbursement_date,
    COUNT(p.payment_id) AS total_payments,
    COALESCE(SUM(p.payment_amount), 0) AS total_paid,
    (l.loan_amount - l.outstanding_balance) AS amount_repaid,
    ROUND(((l.loan_amount - l.outstanding_balance) / l.loan_amount * 100), 2) AS repayment_percentage
FROM loans l
LEFT JOIN payments p ON l.loan_id = p.loan_id
GROUP BY l.loan_id, l.customer_id, l.loan_amount, l.outstanding_balance, l.status, l.disbursement_date;

-- STORED PROCEDURES

DELIMITER //

CREATE PROCEDURE approve_loan_application(
    IN p_application_id INT,
    IN p_reviewed_by INT,
    OUT p_loan_id INT
)
BEGIN
    DECLARE v_customer_id INT;
    DECLARE v_loan_amount DECIMAL(12,2);
    DECLARE v_term_months INT;
    DECLARE v_interest_rate DECIMAL(5,2);
    DECLARE v_monthly_payment DECIMAL(10,2);
    DECLARE v_disbursement_date DATE;
    DECLARE v_maturity_date DATE;
    DECLARE v_loan_purpose VARCHAR(50);
    
    SELECT customer_id, loan_amount, term_months, interest_rate, loan_purpose
    INTO v_customer_id, v_loan_amount, v_term_months, v_interest_rate, v_loan_purpose
    FROM loan_applications
    WHERE application_id = p_application_id;
    
    UPDATE loan_applications
    SET status = 'approved',
        reviewed_by = p_reviewed_by,
        review_date = NOW()
    WHERE application_id = p_application_id;
    
    SET v_disbursement_date = CURDATE();
    SET v_maturity_date = DATE_ADD(v_disbursement_date, INTERVAL v_term_months MONTH);
    SET v_monthly_payment = ROUND((v_loan_amount * (v_interest_rate/100/12) * POW(1 + v_interest_rate/100/12, v_term_months)) / (POW(1 + v_interest_rate/100/12, v_term_months) - 1), 2);
    
    INSERT INTO loans (
        application_id, customer_id, loan_amount, outstanding_balance,
        interest_rate, term_months, monthly_payment, disbursement_date,
        maturity_date, status, next_payment_date, loan_purpose
    ) VALUES (
        p_application_id, v_customer_id, v_loan_amount, v_loan_amount,
        v_interest_rate, v_term_months, v_monthly_payment, v_disbursement_date,
        v_maturity_date, 'active', DATE_ADD(v_disbursement_date, INTERVAL 1 MONTH),
        v_loan_purpose
    );
    
    SET p_loan_id = LAST_INSERT_ID();
    
    CALL generate_payment_schedule(p_loan_id);
END //

CREATE PROCEDURE generate_payment_schedule(IN p_loan_id INT)
BEGIN
    DECLARE v_loan_amount DECIMAL(12,2);
    DECLARE v_interest_rate DECIMAL(5,2);
    DECLARE v_term_months INT;
    DECLARE v_monthly_payment DECIMAL(10,2);
    DECLARE v_disbursement_date DATE;
    DECLARE v_counter INT DEFAULT 1;
    DECLARE v_due_date DATE;
    DECLARE v_remaining_balance DECIMAL(12,2);
    DECLARE v_interest_due DECIMAL(10,2);
    DECLARE v_principal_due DECIMAL(10,2);
    
    SELECT loan_amount, interest_rate, term_months, monthly_payment, disbursement_date
    INTO v_loan_amount, v_interest_rate, v_term_months, v_monthly_payment, v_disbursement_date
    FROM loans
    WHERE loan_id = p_loan_id;
    
    SET v_remaining_balance = v_loan_amount;
    
    WHILE v_counter <= v_term_months DO
        SET v_due_date = DATE_ADD(v_disbursement_date, INTERVAL v_counter MONTH);
        SET v_interest_due = ROUND(v_remaining_balance * (v_interest_rate/100/12), 2);
        SET v_principal_due = v_monthly_payment - v_interest_due;
        
        IF v_counter = v_term_months THEN
            SET v_principal_due = v_remaining_balance;
            SET v_monthly_payment = v_principal_due + v_interest_due;
        END IF;
        
        INSERT INTO payment_schedule (
            loan_id, installment_number, due_date,
            principal_due, interest_due, total_due, status
        ) VALUES (
            p_loan_id, v_counter, v_due_date,
            v_principal_due, v_interest_due, v_monthly_payment, 'pending'
        );
        
        SET v_remaining_balance = v_remaining_balance - v_principal_due;
        SET v_counter = v_counter + 1;
    END WHILE;
END //

CREATE PROCEDURE record_payment(
    IN p_loan_id INT,
    IN p_payment_amount DECIMAL(10,2),
    IN p_payment_date DATE,
    IN p_payment_method VARCHAR(20),
    IN p_transaction_ref VARCHAR(100)
)
BEGIN
    DECLARE v_outstanding_balance DECIMAL(12,2);
    DECLARE v_interest_rate DECIMAL(5,2);
    DECLARE v_interest_amount DECIMAL(10,2);
    DECLARE v_principal_amount DECIMAL(10,2);
    DECLARE v_new_balance DECIMAL(12,2);
    
    SELECT outstanding_balance, interest_rate
    INTO v_outstanding_balance, v_interest_rate
    FROM loans
    WHERE loan_id = p_loan_id;
    
    SET v_interest_amount = ROUND(v_outstanding_balance * (v_interest_rate/100/12), 2);
    SET v_principal_amount = p_payment_amount - v_interest_amount;
    
    IF p_payment_amount < v_interest_amount THEN
        SET v_interest_amount = p_payment_amount;
        SET v_principal_amount = 0;
    END IF;
    
    INSERT INTO payments (
        loan_id, payment_amount, principal_amount, interest_amount,
        payment_date, payment_method, transaction_reference, status
    ) VALUES (
        p_loan_id, p_payment_amount, v_principal_amount, v_interest_amount,
        p_payment_date, p_payment_method, p_transaction_ref, 'completed'
    );
    
    SET v_new_balance = v_outstanding_balance - v_principal_amount;
    
    UPDATE loans
    SET outstanding_balance = v_new_balance,
        status = CASE WHEN v_new_balance <= 0 THEN 'paid' ELSE status END,
        updated_at = NOW()
    WHERE loan_id = p_loan_id;
    
    UPDATE payment_schedule
    SET amount_paid = amount_paid + p_payment_amount,
        status = CASE 
            WHEN amount_paid + p_payment_amount >= total_due THEN 'paid'
            WHEN amount_paid + p_payment_amount > 0 THEN 'partially_paid'
            ELSE status
        END,
        paid_date = CASE WHEN amount_paid + p_payment_amount >= total_due THEN p_payment_date ELSE paid_date END
    WHERE loan_id = p_loan_id
        AND status IN ('pending', 'partially_paid', 'overdue')
    ORDER BY due_date
    LIMIT 1;
END //

CREATE PROCEDURE update_overdue_status()
BEGIN
    UPDATE payment_schedule
    SET status = 'overdue'
    WHERE status = 'pending'
        AND due_date < CURDATE();
END //

DELIMITER ;

-- TRIGGERS

DELIMITER //

CREATE TRIGGER loan_applications_audit
AFTER UPDATE ON loan_applications
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (table_name, record_id, action, old_values, new_values)
    VALUES (
        'loan_applications',
        NEW.application_id,
        'UPDATE',
        JSON_OBJECT('status', OLD.status),
        JSON_OBJECT('status', NEW.status)
    );
END //

CREATE TRIGGER loans_audit
AFTER UPDATE ON loans
FOR EACH ROW
BEGIN
    INSERT INTO audit_log (table_name, record_id, action, old_values, new_values)
    VALUES (
        'loans',
        NEW.loan_id,
        'UPDATE',
        JSON_OBJECT('outstanding_balance', OLD.outstanding_balance, 'status', OLD.status),
        JSON_OBJECT('outstanding_balance', NEW.outstanding_balance, 'status', NEW.status)
    );
END //

DELIMITER ;



