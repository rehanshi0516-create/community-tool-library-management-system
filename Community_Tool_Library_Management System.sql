CREATE DATABASE IF NOT EXISTS CommunityToolLibraryDB;
USE CommunityToolLibraryDB;
-- Table Member
CREATE TABLE Member (
  Member_ID INT AUTO_INCREMENT PRIMARY KEY,
  First_Name VARCHAR(60) NOT NULL,
  Last_Name VARCHAR(60) NOT NULL,
  Email VARCHAR(254) NOT NULL UNIQUE,
  Phone VARCHAR(20) NOT NULL,
  City VARCHAR(80),
  State VARCHAR(80),
  Join_Date DATE NOT NULL,
  Status ENUM('Active','Suspended','Closed') NOT NULL DEFAULT 'Active'
);
-- Table Branch
CREATE TABLE Branch (
  Branch_ID INT AUTO_INCREMENT PRIMARY KEY,
  Branch_Name VARCHAR(120) NOT NULL,
  Street VARCHAR(150) NOT NULL,
  City VARCHAR(80) NOT NULL,
  State VARCHAR(80) NOT NULL,
  Postal_Code VARCHAR(12) NOT NULL,
  Contact_Phone VARCHAR(20) NOT NULL,
  Status ENUM('Active','Inactive') NOT NULL DEFAULT 'Active'
);
-- Table Tool_Category
CREATE TABLE Tool_Category (
  Category_ID INT AUTO_INCREMENT PRIMARY KEY,
  Category_Name VARCHAR(100) NOT NULL UNIQUE,
  Description TEXT,
  Safety_Level VARCHAR(30) NOT NULL
);
-- Table Staff
CREATE TABLE Staff (
  Staff_ID INT AUTO_INCREMENT PRIMARY KEY,
  First_Name VARCHAR(60) NOT NULL,
  Last_Name VARCHAR(60) NOT NULL,
  Role VARCHAR(60) NOT NULL,
  Phone VARCHAR(20) NOT NULL,
  Email VARCHAR(254) UNIQUE,
  Branch_ID INT NOT NULL,
  Employment_Status ENUM('Active','Inactive') NOT NULL DEFAULT 'Active',
  FOREIGN KEY (Branch_ID) REFERENCES Branch(Branch_ID)
    ON UPDATE CASCADE ON DELETE RESTRICT
);
-- Table Tool
CREATE TABLE Tool (
  Tool_ID INT AUTO_INCREMENT PRIMARY KEY,
  Category_ID INT NOT NULL,
  Branch_ID INT NOT NULL,
  Tool_Name VARCHAR(120) NOT NULL,
  Brand VARCHAR(80), Model VARCHAR(80), Serial_No VARCHAR(100) UNIQUE,
  Purchase_Date DATE,
  Condition_Status ENUM('Good','Fair','Damaged','Unsafe') NOT NULL,
  Availability_Status ENUM('Available','Reserved','On_Loan','Maintenance','Retired') NOT NULL DEFAULT 'Available',
  FOREIGN KEY (Category_ID) REFERENCES Tool_Category(Category_ID),
  FOREIGN KEY (Branch_ID) REFERENCES Branch(Branch_ID)
);
-- Table Reservation
CREATE TABLE Reservation (
  Reservation_ID INT AUTO_INCREMENT PRIMARY KEY,
  Member_ID INT NOT NULL,
  Tool_ID INT NOT NULL,
  Reserved_From DATETIME NOT NULL,
  Reserved_To DATETIME NOT NULL,
  Created_At DATETIME NOT NULL,
  Status ENUM('Pending','Confirmed','Collected','Cancelled','Expired') NOT NULL DEFAULT 'Pending',
  CHECK (Reserved_To > Reserved_From),
  FOREIGN KEY (Member_ID) REFERENCES Member(Member_ID),
  FOREIGN KEY (Tool_ID) REFERENCES Tool(Tool_ID)
);
-- Table Loan
CREATE TABLE Loan (
  Loan_ID INT AUTO_INCREMENT PRIMARY KEY,
  Member_ID INT NOT NULL, Tool_ID INT NOT NULL,
  Checkout_Branch_ID INT NOT NULL,
  Checkout_Date DATE NOT NULL, Due_Date DATE NOT NULL,
  Return_Date DATE, Return_Branch_ID INT,
  Status ENUM('Open','Returned','Overdue','Lost') NOT NULL DEFAULT 'Open',
  CHECK (Due_Date >= Checkout_Date),
  CHECK (Return_Date IS NULL OR Return_Date >= Checkout_Date),
  FOREIGN KEY (Member_ID) REFERENCES Member(Member_ID),
  FOREIGN KEY (Tool_ID) REFERENCES Tool(Tool_ID),
  FOREIGN KEY (Checkout_Branch_ID) REFERENCES Branch(Branch_ID),
  FOREIGN KEY (Return_Branch_ID) REFERENCES Branch(Branch_ID)
);
-- Table Inspection
CREATE TABLE Inspection (
  Inspection_ID INT AUTO_INCREMENT PRIMARY KEY,
  Tool_ID INT NOT NULL, Loan_ID INT, Staff_ID INT NOT NULL,
  Inspection_Date DATETIME NOT NULL,
  Condition_Before VARCHAR(40) NOT NULL,
  Condition_After VARCHAR(40) NOT NULL,
  Notes TEXT,
  Result ENUM('Pass','Repair_Required','Unsafe') NOT NULL,
  FOREIGN KEY (Tool_ID) REFERENCES Tool(Tool_ID),
  FOREIGN KEY (Loan_ID) REFERENCES Loan(Loan_ID) ON DELETE SET NULL,
  FOREIGN KEY (Staff_ID) REFERENCES Staff(Staff_ID)
);
-- Table Maintenance_Record
CREATE TABLE Maintenance_Record (
  Maintenance_ID INT AUTO_INCREMENT PRIMARY KEY,
  Tool_ID INT NOT NULL, Staff_ID INT NOT NULL,
  Start_Date DATE NOT NULL, End_Date DATE,
  Maintenance_Type VARCHAR(80) NOT NULL,
  Issue_Description TEXT NOT NULL,
  Cost DECIMAL(10,2) NOT NULL CHECK (Cost >= 0),
  Status ENUM('Open','In_Progress','Completed') NOT NULL DEFAULT 'Open',
  CHECK (End_Date IS NULL OR End_Date >= Start_Date),
  FOREIGN KEY (Tool_ID) REFERENCES Tool(Tool_ID),
  FOREIGN KEY (Staff_ID) REFERENCES Staff(Staff_ID)
);
-- Table Workshop
CREATE TABLE Workshop (
  Workshop_ID INT AUTO_INCREMENT PRIMARY KEY,
  Branch_ID INT NOT NULL, Staff_ID INT NOT NULL,
  Title VARCHAR(150) NOT NULL, Topic TEXT NOT NULL,
  Session_Date DATE NOT NULL, Start_Time TIME NOT NULL,
  Duration_Minutes INT NOT NULL CHECK (Duration_Minutes > 0),
  Capacity INT NOT NULL CHECK (Capacity > 0),
  Status ENUM('Planned','Open','Completed','Cancelled') NOT NULL DEFAULT 'Planned',
  FOREIGN KEY (Branch_ID) REFERENCES Branch(Branch_ID),
  FOREIGN KEY (Staff_ID) REFERENCES Staff(Staff_ID)
);
-- Table Workshop_Registration
CREATE TABLE Workshop_Registration (
  Registration_ID INT AUTO_INCREMENT PRIMARY KEY,
  Workshop_ID INT NOT NULL, Member_ID INT NOT NULL,
  Registered_At DATETIME NOT NULL,
  Attendance_Status ENUM('Registered','Attended','Absent','Cancelled') NOT NULL 
DEFAULT 'Registered',
  Cancellation_Time DATETIME,
  FOREIGN KEY (Workshop_ID) REFERENCES Workshop(Workshop_ID) ON DELETE 
CASCADE,
  FOREIGN KEY (Member_ID) REFERENCES Member(Member_ID)
);
-- Table Fine
CREATE TABLE Fine (
  Fine_ID INT AUTO_INCREMENT PRIMARY KEY,
  Loan_ID INT NOT NULL, Member_ID INT NOT NULL,
  Fine_Type ENUM('Late_Return','Damage','Missing_Parts') NOT NULL,
  Amount DECIMAL(10,2) NOT NULL CHECK (Amount >= 0),
  Issued_Date DATE NOT NULL, Paid_Date DATE,
  Status ENUM('Unpaid','Partially_Paid','Paid','Waived') NOT NULL DEFAULT 'Unpaid',
  CHECK (Status <> 'Paid' OR Paid_Date IS NOT NULL),
  FOREIGN KEY (Loan_ID) REFERENCES Loan(Loan_ID),
  FOREIGN KEY (Member_ID) REFERENCES Member(Member_ID)
);


-- PHASE 3: Additional CHECK constraints reported in the normalization phase.
-- Run these only once after creating the tables.
ALTER TABLE Workshop_Registration
ADD CONSTRAINT chk_registration_cancel_time
CHECK (Cancellation_Time IS NULL OR Cancellation_Time >= Registered_At);

ALTER TABLE Fine
ADD CONSTRAINT chk_fine_paid_date
CHECK (Paid_Date IS NULL OR Paid_Date >= Issued_Date);




-- Cursor 1 - Loan tracking report
USE CommunityToolLibraryDB;
DELIMITER $$
DROP PROCEDURE IF EXISTS loan_tracking_report$$
CREATE PROCEDURE loan_tracking_report()
BEGIN
-- Variable to detect the end of cursor records
DECLARE v_done INT DEFAULT 0;
-- Variables to store fetched records
DECLARE v_loan_id INT;
DECLARE v_member_name VARCHAR(125);
DECLARE v_tool_name VARCHAR(120);
DECLARE v_checkout_date DATE;
DECLARE v_due_date DATE;
DECLARE v_return_date DATE;
DECLARE v_status VARCHAR(20);
-- Variables calculated inside the loop
DECLARE v_days_late INT;
DECLARE v_remark VARCHAR(40);
-- Cursor to fetch loan-wise details
DECLARE loan_cursor CURSOR FOR
SELECT
l.Loan_ID,
CONCAT(m.First_Name, ' ', m.Last_Name),
t.Tool_Name,
l.Checkout_Date,
l.Due_Date,
l.Return_Date,
l.Status
FROM Loan l
INNER JOIN Member m
ON l.Member_ID = m.Member_ID
INNER JOIN Tool t
ON l.Tool_ID = t.Tool_ID
ORDER BY l.Loan_ID;
-- Handler to detect when no more records are available
DECLARE CONTINUE HANDLER FOR NOT FOUND
SET v_done = 1;
-- Exception handler for SQL errors
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
DROP TEMPORARY TABLE IF EXISTS temp_loan_report;
RESIGNAL;
END;
-- Create an empty temporary table for storing the report
DROP TEMPORARY TABLE IF EXISTS temp_loan_report;
CREATE TEMPORARY TABLE temp_loan_report (
Loan_ID INT,
Member_Name VARCHAR(125),
Tool_Name VARCHAR(120),
Checkout_Date DATE,
Due_Date DATE,
Return_Date DATE,
Loan_Status VARCHAR(20),
Days_Late INT,
Loan_Remark VARCHAR(40)
);
-- Open the cursor
OPEN loan_cursor;
loan_loop: LOOP
-- Fetch one loan at a time
FETCH loan_cursor INTO
v_loan_id,
v_member_name,
v_tool_name,
v_checkout_date,
v_due_date,
v_return_date,
v_status;
-- Exit loop when no more records are available
IF v_done = 1 THEN
LEAVE loan_loop;
END IF;
-- Calculate the number of late days and decide the remark
IF v_return_date IS NULL THEN
SET v_days_late = GREATEST(DATEDIFF(CURDATE(), v_due_date), 0);
IF v_days_late > 0 THEN
SET v_remark = 'Not returned - overdue';
ELSE
SET v_remark = 'Not returned - within due date';
END IF;
ELSE
SET v_days_late = GREATEST(DATEDIFF(v_return_date, v_due_date), 0);
IF v_days_late > 0 THEN
SET v_remark = 'Returned late';
ELSE
SET v_remark = 'Returned on time';
END IF;
END IF;
-- Insert the processed record into the temporary report table
INSERT INTO temp_loan_report
VALUES (
v_loan_id,
v_member_name,
v_tool_name,
v_checkout_date,
v_due_date,
v_return_date,
v_status,
v_days_late,
v_remark
);
END LOOP;
-- Close the cursor
CLOSE loan_cursor;
-- Detailed loan tracking report
SELECT *
FROM temp_loan_report
ORDER BY Loan_ID;
-- Overall loan summary
SELECT
COUNT(Loan_ID) AS Total_Loans,
SUM(CASE WHEN Return_Date IS NOT NULL THEN 1 ELSE 0 END) AS Returned_Loans,
SUM(CASE WHEN Return_Date IS NULL THEN 1 ELSE 0 END) AS Not_Returned_Loans,
SUM(CASE WHEN Loan_Remark = 'Not returned - overdue' THEN 1 ELSE 0 END) AS Overdue_Loans
FROM temp_loan_report;
-- Remove temporary table after displaying the report
DROP TEMPORARY TABLE IF EXISTS temp_loan_report;
END $$
DELIMITER ;



-- Cursor 2 - Workshop attendance report
USE CommunityToolLibraryDB;
DELIMITER $$
DROP PROCEDURE IF EXISTS workshop_attendance_report$$
CREATE PROCEDURE workshop_attendance_report()
BEGIN
DECLARE v_done INT DEFAULT 0;
DECLARE v_workshop_id INT;
DECLARE v_title VARCHAR(150);
DECLARE v_branch_name VARCHAR(120);
DECLARE v_session_date DATE;
DECLARE v_capacity INT;
DECLARE v_registration_id INT;
DECLARE v_member_name VARCHAR(125);
DECLARE v_attendance VARCHAR(20);
DECLARE v_remark VARCHAR(30);
-- Cursor declaration
DECLARE attendance_cursor CURSOR FOR
SELECT
w.Workshop_ID,
w.Title,
b.Branch_Name,
w.Session_Date,
w.Capacity,
wr.Registration_ID,
CONCAT(m.First_Name, ' ', m.Last_Name),
wr.Attendance_Status
FROM Workshop_Registration wr
INNER JOIN Workshop w
ON wr.Workshop_ID = w.Workshop_ID
INNER JOIN Branch b
ON w.Branch_ID = b.Branch_ID
INNER JOIN Member m
ON wr.Member_ID = m.Member_ID
ORDER BY w.Workshop_ID, wr.Registration_ID;
-- Handler for end of cursor records
DECLARE CONTINUE HANDLER FOR NOT FOUND
SET v_done = 1;
-- Exception handler
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
DROP TEMPORARY TABLE IF EXISTS temp_attendance_report;
RESIGNAL;
END;
-- Create an empty temporary report table
DROP TEMPORARY TABLE IF EXISTS temp_attendance_report;
CREATE TEMPORARY TABLE temp_attendance_report (
Workshop_ID INT,
Title VARCHAR(150),
Branch_Name VARCHAR(120),
Session_Date DATE,
Capacity INT,
Registration_ID INT,
Member_Name VARCHAR(125),
Attendance_Status VARCHAR(20),
Participation_Remark VARCHAR(30)
);
-- Open cursor
OPEN attendance_cursor;
attendance_loop: LOOP
-- Fetch one registration record
FETCH attendance_cursor INTO
v_workshop_id,
v_title,
v_branch_name,
v_session_date,
v_capacity,
v_registration_id,
v_member_name,
v_attendance;
IF v_done = 1 THEN
LEAVE attendance_loop;
END IF;
-- Classify the registration according to its attendance status
SET v_remark = CASE v_attendance
WHEN 'Attended' THEN 'Participated'
WHEN 'Absent' THEN 'Did not attend'
WHEN 'Cancelled' THEN 'Cancelled by member'
ELSE 'Awaiting session'
END;
-- Insert fetched record into temporary table
INSERT INTO temp_attendance_report
VALUES (
v_workshop_id,
v_title,
v_branch_name,
v_session_date,
v_capacity,
v_registration_id,
v_member_name,
v_attendance,
v_remark
);
END LOOP;
-- Close cursor
CLOSE attendance_cursor;
-- Detailed registration report
SELECT *
FROM temp_attendance_report
ORDER BY Workshop_ID, Registration_ID;
-- Workshop-wise attendance summary
SELECT
Workshop_ID,
Title,
Capacity,
COUNT(Registration_ID) AS Total_Registrations,
SUM(CASE WHEN Attendance_Status = 'Attended' THEN 1 ELSE 0 END) AS Attended,
SUM(CASE WHEN Attendance_Status = 'Absent' THEN 1 ELSE 0 END) AS Absent,
SUM(CASE WHEN Attendance_Status = 'Cancelled' THEN 1 ELSE 0 END) AS Cancelled,
SUM(CASE WHEN Attendance_Status = 'Registered' THEN 1 ELSE 0 END) AS Awaiting_Session
FROM temp_attendance_report
GROUP BY Workshop_ID, Title, Capacity
ORDER BY Workshop_ID;
-- Remove temporary table
DROP TEMPORARY TABLE IF EXISTS temp_attendance_report;
END $$
DELIMITER ;



-- Function 1 - Calculate overdue days
USE CommunityToolLibraryDB;
DELIMITER $$
DROP FUNCTION IF EXISTS calculate_days_overdue$$
CREATE FUNCTION calculate_days_overdue(p_loan_id INT)
RETURNS INT
READS SQL DATA
BEGIN
DECLARE v_due_date DATE DEFAULT NULL;
DECLARE v_return_date DATE DEFAULT NULL;
DECLARE v_days INT DEFAULT NULL;
-- Handle missing loan record
DECLARE CONTINUE HANDLER FOR NOT FOUND
SET v_days = NULL;
-- Retrieve the loan dates
SELECT Due_Date, Return_Date
INTO v_due_date, v_return_date
FROM Loan
WHERE Loan_ID = p_loan_id;
-- The loan does not exist
IF v_due_date IS NULL THEN
RETURN NULL;
END IF;
-- Loan not yet returned: count the days up to today
IF v_return_date IS NULL THEN
SET v_days = GREATEST(DATEDIFF(CURDATE(), v_due_date), 0);
ELSE
-- Loan returned: count the days between the due date and the return date
SET v_days = GREATEST(DATEDIFF(v_return_date, v_due_date), 0);
END IF;
RETURN v_days;
END $$
DELIMITER ;



-- Function 2 - Calculate member unpaid fines
USE CommunityToolLibraryDB;
DELIMITER $$
DROP FUNCTION IF EXISTS calculate_member_unpaid_fines$$
CREATE FUNCTION calculate_member_unpaid_fines(p_member_id INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
DECLARE v_total DECIMAL(10,2) DEFAULT 0;
-- Return NULL when the member does not exist
IF NOT EXISTS (
SELECT 1 FROM Member
WHERE Member_ID = p_member_id
) THEN
RETURN NULL;
END IF;
-- Add up all fines that are still Unpaid or Partially_Paid
SELECT COALESCE(SUM(Amount), 0)
INTO v_total
FROM Fine
WHERE Member_ID = p_member_id
AND Status IN ('Unpaid', 'Partially_Paid');
RETURN v_total;
END $$
DELIMITER ;



-- Procedure 1 - Issue a loan
USE CommunityToolLibraryDB;
DELIMITER $$
DROP PROCEDURE IF EXISTS issue_loan$$
CREATE PROCEDURE issue_loan(
IN p_member_id INT,
IN p_tool_id INT,
IN p_branch_id INT,
IN p_due_date DATE
)
BEGIN
DECLARE v_loan_id INT;
DECLARE v_member_status VARCHAR(20);
DECLARE v_availability VARCHAR(20);
DECLARE v_condition VARCHAR(20);
-- Handle SQL exceptions
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
ROLLBACK;
RESIGNAL;
END;
-- Validate member
IF NOT EXISTS (
SELECT 1 FROM Member
WHERE Member_ID = p_member_id
) THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Invalid Member ID';
END IF;
SELECT Status INTO v_member_status
FROM Member
WHERE Member_ID = p_member_id;
IF v_member_status <> 'Active' THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Member is not active and cannot borrow tools';
END IF;
-- Validate tool
IF NOT EXISTS (
SELECT 1 FROM Tool
WHERE Tool_ID = p_tool_id
) THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Invalid Tool ID';
END IF;
SELECT Availability_Status, Condition_Status
INTO v_availability, v_condition
FROM Tool
WHERE Tool_ID = p_tool_id;
IF v_availability <> 'Available' THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Tool is not available for loan';
END IF;
IF v_condition = 'Unsafe' THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Unsafe tool cannot be lent';
END IF;
-- Validate checkout branch
IF NOT EXISTS (
SELECT 1 FROM Branch
WHERE Branch_ID = p_branch_id
) THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Invalid Branch ID';
END IF;
-- Validate due date
IF p_due_date < CURDATE() THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Due date cannot be in the past';
END IF;
-- Issue the loan and mark the tool as On_Loan in one transaction
START TRANSACTION;
INSERT INTO Loan
(
Member_ID,
Tool_ID,
Checkout_Branch_ID,
Checkout_Date,
Due_Date,
Status
)
VALUES
(
p_member_id,
p_tool_id,
p_branch_id,
CURDATE(),
p_due_date,
'Open'
);
SET v_loan_id = LAST_INSERT_ID();
UPDATE Tool
SET Availability_Status = 'On_Loan'
WHERE Tool_ID = p_tool_id;
COMMIT;
-- Display the new loan ID
SELECT
v_loan_id AS New_Loan_ID,
'Loan Issued Successfully' AS Message;
END $$
DELIMITER ;



-- Procedure 2 - Return a tool and calculate fine
USE CommunityToolLibraryDB;
DELIMITER $$
DROP PROCEDURE IF EXISTS return_tool$$
CREATE PROCEDURE return_tool(
IN p_loan_id INT,
IN p_return_branch_id INT,
IN p_fine_per_day DECIMAL(10,2)
)
BEGIN
DECLARE v_due_date DATE;
DECLARE v_status VARCHAR(20);
DECLARE v_member_id INT;
DECLARE v_tool_id INT;
DECLARE v_days_late INT DEFAULT 0;
DECLARE v_fine DECIMAL(10,2) DEFAULT 0;
-- Handle SQL exceptions
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
ROLLBACK;
RESIGNAL;
END;
-- Validate loan
IF NOT EXISTS (
SELECT 1 FROM Loan
WHERE Loan_ID = p_loan_id
) THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Invalid Loan ID';
END IF;
SELECT Due_Date, Status, Member_ID, Tool_ID
INTO v_due_date, v_status, v_member_id, v_tool_id
FROM Loan
WHERE Loan_ID = p_loan_id;
IF v_status IN ('Returned', 'Lost') THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'This loan is already closed';
END IF;
-- Validate return branch
IF NOT EXISTS (
SELECT 1 FROM Branch
WHERE Branch_ID = p_return_branch_id
) THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Invalid Branch ID';
END IF;
-- Validate fine rate
IF p_fine_per_day < 0 THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT = 'Fine per day cannot be negative';
END IF;
-- Calculate late days and the late-return fine
SET v_days_late = GREATEST(DATEDIFF(CURDATE(), v_due_date), 0);
SET v_fine = v_days_late * p_fine_per_day;
-- Close the loan, free the tool and add the fine in one transaction
START TRANSACTION;
UPDATE Loan
SET Return_Date = CURDATE(),
Return_Branch_ID = p_return_branch_id,
Status = 'Returned'
WHERE Loan_ID = p_loan_id;
UPDATE Tool
SET Availability_Status = 'Available'
WHERE Tool_ID = v_tool_id;
IF v_fine > 0 THEN
INSERT INTO Fine
(
Loan_ID,
Member_ID,
Fine_Type,
Amount,
Issued_Date,
Status
)
VALUES
(
p_loan_id,
v_member_id,
'Late_Return',
v_fine,
CURDATE(),
'Unpaid'
);
END IF;
COMMIT;
-- Display the result
SELECT
p_loan_id AS Loan_ID,
v_days_late AS Days_Late,
v_fine AS Fine_Charged,
'Tool Returned Successfully' AS Message;
END $$
DELIMITER ;



-- Trigger 1 - Prevent unavailable or unsafe tool loans
USE CommunityToolLibraryDB;
DELIMITER $$
DROP TRIGGER IF EXISTS prevent_loan_of_unavailable_tool$$
CREATE TRIGGER prevent_loan_of_unavailable_tool
BEFORE INSERT ON Loan
FOR EACH ROW
BEGIN
DECLARE v_availability VARCHAR(20);
DECLARE v_condition VARCHAR(20);
-- Find the availability and condition of the tool
SELECT Availability_Status, Condition_Status
INTO v_availability, v_condition
FROM Tool
WHERE Tool_ID = NEW.Tool_ID;
-- Only an available tool can be lent
IF v_availability <> 'Available' THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT =
'Invalid loan: Tool is not available for loan';
END IF;
-- An unsafe tool must never be lent
IF v_condition = 'Unsafe' THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT =
'Invalid loan: Unsafe tool cannot be lent';
END IF;
END $$
DELIMITER ;



-- Trigger 2 - Prevent invalid workshop registrations
USE CommunityToolLibraryDB;
DELIMITER $$
DROP TRIGGER IF EXISTS prevent_invalid_workshop_registration$$
CREATE TRIGGER prevent_invalid_workshop_registration
BEFORE INSERT ON Workshop_Registration
FOR EACH ROW
BEGIN
DECLARE v_status VARCHAR(20);
DECLARE v_capacity INT;
DECLARE v_active_registrations INT;
-- Find the status and capacity of the workshop
SELECT Status, Capacity
INTO v_status, v_capacity
FROM Workshop
WHERE Workshop_ID = NEW.Workshop_ID;
-- Registration is not allowed for completed or cancelled workshops
IF v_status IN ('Completed', 'Cancelled') THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT =
'Registration closed: Workshop is completed or cancelled';
END IF;
-- Count the registrations that are still active
SELECT COUNT(*)
INTO v_active_registrations
FROM Workshop_Registration
WHERE Workshop_ID = NEW.Workshop_ID
AND Attendance_Status <> 'Cancelled';
-- Registration is not allowed when the workshop is full
IF v_active_registrations >= v_capacity THEN
SIGNAL SQLSTATE '45000'
SET MESSAGE_TEXT =
'Registration closed: Workshop is full';
END IF;
END $$


DELIMITER ;

-- QUICK CHECKS AFTER DATABASE CREATION
SHOW TABLES;
DESC Member;
SELECT COUNT(*) AS Member_Count FROM Member;
SELECT COUNT(*) AS Tool_Count FROM Tool;
