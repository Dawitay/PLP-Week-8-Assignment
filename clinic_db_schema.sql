-- clinic_db_schema.sql
-- Clinic Booking & Medical Records Database Schema for Week 8 Final Project
-- MySQL / MariaDB (InnoDB). Run this file in your salesdb or local MySQL instance.
-- Note: adjust user privileges / database name as needed.

-- Drop db if exists (uncomment if you want to recreate)
-- DROP DATABASE IF EXISTS clinic_db;

CREATE DATABASE IF NOT EXISTS clinic_db
CHARACTER SET = utf8mb4
COLLATE = utf8mb4_unicode_ci;

USE clinic_db;

-- --------------------------------------------------
-- Table: specialties (lookup table for doctor's specialty)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS specialties (
    specialty_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: doctors
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS doctors (
    doctor_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    phone VARCHAR(50),
    specialty_id INT,
    hire_date DATE,
    active TINYINT(1) DEFAULT 1,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_doctor_specialty FOREIGN KEY (specialty_id) REFERENCES specialties(specialty_id)
        ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE INDEX idx_doctor_name ON doctors(last_name, first_name);

-- --------------------------------------------------
-- Table: patients
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS patients (
    patient_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    date_of_birth DATE,
    gender ENUM('Male','Female','Other') DEFAULT 'Other',
    email VARCHAR(255),
    phone VARCHAR(50),
    address TEXT,
    emergency_contact_name VARCHAR(150),
    emergency_contact_phone VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE INDEX idx_patient_name ON patients(last_name, first_name);

-- --------------------------------------------------
-- Table: services (medical services / procedures)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS services (
    service_id INT AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(50) NOT NULL UNIQUE, -- e.g., SRV-001
    name VARCHAR(150) NOT NULL,
    description TEXT,
    base_price DECIMAL(10,2) NOT NULL DEFAULT 0.00,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: appointments
-- Each appointment is between one patient and one doctor (simpler model).
-- If you need multiple doctors per appointment, add an appointment_doctors linking table.
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS appointments (
    appointment_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT NOT NULL,
    doctor_id INT NOT NULL,
    scheduled_at DATETIME NOT NULL,
    duration_minutes INT DEFAULT 30,
    status ENUM('Scheduled','Completed','Cancelled','No-Show') DEFAULT 'Scheduled',
    notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_appointment_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_appointment_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id)
        ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE INDEX idx_appointment_patient ON appointments(patient_id);
CREATE INDEX idx_appointment_doctor ON appointments(doctor_id);
CREATE INDEX idx_appointment_schedule ON appointments(scheduled_at);

-- --------------------------------------------------
-- Table: appointment_services (many-to-many: appointment <-> services)
-- An appointment can include multiple services; a service can belong to many appointments.
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS appointment_services (
    appointment_id INT NOT NULL,
    service_id INT NOT NULL,
    qty INT NOT NULL DEFAULT 1,
    unit_price DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (appointment_id, service_id),
    CONSTRAINT fk_as_appointment FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_as_service FOREIGN KEY (service_id) REFERENCES services(service_id)
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: medications
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS medications (
    medication_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    form VARCHAR(50), -- tablet, cream, injection...
    standard_dosage VARCHAR(100),
    notes TEXT,
    UNIQUE KEY (name)
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: patient_medications (many-to-many: patient <-> medication)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS patient_medications (
    patient_id INT NOT NULL,
    medication_id INT NOT NULL,
    start_date DATE,
    end_date DATE,
    dosage_instructions TEXT,
    PRIMARY KEY (patient_id, medication_id, start_date), -- allow same med later with different start_date
    CONSTRAINT fk_pm_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id) ON DELETE CASCADE,
    CONSTRAINT fk_pm_med FOREIGN KEY (medication_id) REFERENCES medications(medication_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: prescriptions (prescribed by doctor for a patient, linked to appointment optionally)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS prescriptions (
    prescription_id INT AUTO_INCREMENT PRIMARY KEY,
    appointment_id INT,
    patient_id INT NOT NULL,
    doctor_id INT NOT NULL,
    prescribed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    CONSTRAINT fk_prescription_appointment FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id) ON DELETE SET NULL,
    CONSTRAINT fk_prescription_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id) ON DELETE CASCADE,
    CONSTRAINT fk_prescription_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(doctor_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: prescription_items (medication entries for each prescription)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS prescription_items (
    prescription_item_id INT AUTO_INCREMENT PRIMARY KEY,
    prescription_id INT NOT NULL,
    medication_id INT NOT NULL,
    dosage VARCHAR(100),
    frequency VARCHAR(100),
    duration_days INT,
    notes TEXT,
    CONSTRAINT fk_pi_prescription FOREIGN KEY (prescription_id) REFERENCES prescriptions(prescription_id) ON DELETE CASCADE,
    CONSTRAINT fk_pi_med FOREIGN KEY (medication_id) REFERENCES medications(medication_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Table: invoices (billing)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS invoices (
    invoice_id INT AUTO_INCREMENT PRIMARY KEY,
    appointment_id INT, -- invoice can be tied to appointment
    patient_id INT NOT NULL,
    issued_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    total_amount DECIMAL(12,2) DEFAULT 0.00,
    paid_amount DECIMAL(12,2) DEFAULT 0.00,
    status ENUM('Unpaid','Partial','Paid','Cancelled') DEFAULT 'Unpaid',
    notes TEXT,
    CONSTRAINT fk_invoice_appointment FOREIGN KEY (appointment_id) REFERENCES appointments(appointment_id) ON DELETE SET NULL,
    CONSTRAINT fk_invoice_patient FOREIGN KEY (patient_id) REFERENCES patients(patient_id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_invoice_patient ON invoices(patient_id);

-- --------------------------------------------------
-- Table: invoice_items (line items, referencing appointment_services or generic service)
-- --------------------------------------------------
CREATE TABLE IF NOT EXISTS invoice_items (
    invoice_item_id INT AUTO_INCREMENT PRIMARY KEY,
    invoice_id INT NOT NULL,
    service_id INT,
    description VARCHAR(255),
    quantity INT DEFAULT 1,
    unit_price DECIMAL(12,2) DEFAULT 0.00,
    line_total DECIMAL(12,2) GENERATED ALWAYS AS (quantity * unit_price) VIRTUAL,
    CONSTRAINT fk_ii_invoice FOREIGN KEY (invoice_id) REFERENCES invoices(invoice_id) ON DELETE CASCADE,
    CONSTRAINT fk_ii_service FOREIGN KEY (service_id) REFERENCES services(service_id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- --------------------------------------------------
-- Additional constraints / triggers (simple example)
-- --------------------------------------------------
-- Example trigger: auto-update invoice total after insert into invoice_items
DELIMITER $$
CREATE TRIGGER trg_invoice_items_after_insert
AFTER INSERT ON invoice_items
FOR EACH ROW
BEGIN
    UPDATE invoices
    SET total_amount = IFNULL(total_amount,0) + NEW.quantity * NEW.unit_price
    WHERE invoice_id = NEW.invoice_id;
END$$
DELIMITER ;

-- (Optional) Trigger for deletion: subtract on delete
DELIMITER $$
CREATE TRIGGER trg_invoice_items_after_delete
AFTER DELETE ON invoice_items
FOR EACH ROW
BEGIN
    UPDATE invoices
    SET total_amount = IFNULL(total_amount,0) - OLD.quantity * OLD.unit_price
    WHERE invoice_id = OLD.invoice_id;
END$$
DELIMITER ;

-- --------------------------------------------------
-- Sample data (uncomment to load a few rows for testing)
-- --------------------------------------------------
/*
INSERT INTO specialties (name, description) VALUES ('General Practitioner','Primary care'), ('Pediatrics','Child care'), ('ENT','Ear nose throat');

INSERT INTO doctors (first_name, last_name, email, phone, specialty_id, hire_date) VALUES
('Lulit','Bekele','lulit.bekele@example.com','+251911000111',1,'2020-01-10'),
('Samuel','Kebede','samuel.k@example.com','+251911000222',2,'2019-05-20');

INSERT INTO patients (first_name,last_name,date_of_birth,gender,email,phone,address) VALUES
('John','Doe','1987-06-15','Male','john.doe@example.com','+251911000333','Addis Ababa'),
('Jane','Smith','1990-12-01','Female','jane.smith@example.com','+251911000444','Bole');

INSERT INTO services (code,name,description,base_price) VALUES
('CONSULT','Consultation','General consultation',30.00),
('XRAY','X-Ray','Chest X-Ray',50.00),
('BLOOD','Blood Test','Complete blood count',20.00);

-- Create an appointment and link services
INSERT INTO appointments (patient_id,doctor_id,scheduled_at,duration_minutes,status) VALUES (1,1,'2025-09-01 10:00:00',30,'Scheduled');
INSERT INTO appointment_services (appointment_id,service_id,qty,unit_price) VALUES (1,1,1,30.00), (1,3,1,20.00);

-- Make an invoice
INSERT INTO invoices (appointment_id,patient_id,issued_at,paid_amount,status) VALUES (1,1,NOW(),0.00,'Unpaid');
INSERT INTO invoice_items (invoice_id,service_id,description,quantity,unit_price) VALUES (1,1,'Consultation',1,30.00), (1,3,'Blood Test',1,20.00);
*/

-- --------------------------------------------------
-- Example useful queries (for documentation)
-- --------------------------------------------------
/*
-- 1) List upcoming appointments with patient and doctor:
SELECT a.appointment_id, a.scheduled_at, p.first_name AS patient_first, p.last_name AS patient_last,
       d.first_name AS doctor_first, d.last_name AS doctor_last, a.status
FROM appointments a
JOIN patients p ON a.patient_id = p.patient_id
JOIN doctors d ON a.doctor_id = d.doctor_id
WHERE a.scheduled_at >= NOW()
ORDER BY a.scheduled_at;

-- 2) Invoice summary for a patient:
SELECT i.invoice_id, i.issued_at, i.total_amount, i.paid_amount, i.status
FROM invoices i
WHERE i.patient_id = 1;

-- 3) Service counts (how many times each service has been provided):
SELECT s.name, COUNT(*) AS times_provided, SUM(asv.qty) AS total_qty
FROM services s
JOIN appointment_services asv ON s.service_id = asv.service_id
GROUP BY s.service_id, s.name
ORDER BY times_provided DESC;
*/
