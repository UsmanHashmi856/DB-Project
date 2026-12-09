-- Smart Car Showroom Management System
-- DML script: realistic sample data for all tables.
-- Run ddl.sql first, then this script on the new empty database.
-- IDs start from 1 in a fresh database, so the foreign key values below line up.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- the five roles
INSERT INTO Roles (RoleName, Description) VALUES
('Administrator', 'Full access to the system'),
('Sales Consultant', 'Handles customers, inquiries and bookings'),
('Workshop Manager', 'Manages workshops and service jobs'),
('Inventory Manager', 'Manages vehicles and spare parts stock'),
('Finance Officer', 'Manages payments, invoices and expenses');
GO

-- showroom branches
INSERT INTO Branches (BranchName, City, Address, Phone, MonthlyBudget) VALUES
('Lahore Gulberg Showroom', 'Lahore', '45-Main Boulevard, Gulberg III, Lahore', '042-35761234', 25000000),
('Islamabad Blue Area Showroom', 'Islamabad', 'Plot 12, Jinnah Avenue, Blue Area, Islamabad', '051-2876543', 22000000),
('Karachi Shahrah-e-Faisal Showroom', 'Karachi', 'Block 6, PECHS, Shahrah-e-Faisal, Karachi', '021-34567890', 28000000),
('Rawalpindi Saddar Showroom', 'Rawalpindi', 'Bank Road, Saddar, Rawalpindi', '051-5123456', 15000000),
('Faisalabad Canal Road Showroom', 'Faisalabad', 'Canal Road, near Abdullahpur, Faisalabad', '041-8765432', 12000000);
GO

-- staff user accounts
-- Demo passwords: admin = Admin@123, consultants = Sales@123, workshop = Workshop@123, inventory = Inventory@123, finance = Finance@123
INSERT INTO Users (FullName, Username, PasswordHash, Email, Phone, RoleID, BranchID, CreatedAt) VALUES
('System Administrator', 'admin', '$2b$10$c4KLEl5H9RMDMKf0MdEBUe3QPPLoSQo8QMQ8RC/Jz.jTqhE2xuIZy', 'admin@smartcars.pk', '0300-5500101', 1, NULL, '2026-01-05 00:00'),
('Hamza Tariq', 'hamza.tariq', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'hamza.tariq@smartcars.pk', '0300-5500108', 2, 1, '2026-01-08 00:00'),
('Ayesha Malik', 'ayesha.malik', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'ayesha.malik@smartcars.pk', '0300-5500115', 2, 1, '2026-01-11 00:00'),
('Bilal Ahmed', 'bilal.ahmed', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'bilal.ahmed@smartcars.pk', '0300-5500122', 2, 2, '2026-01-14 00:00'),
('Sana Iqbal', 'sana.iqbal', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'sana.iqbal@smartcars.pk', '0300-5500129', 2, 2, '2026-01-17 00:00'),
('Usman Shah', 'usman.shah', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'usman.shah@smartcars.pk', '0300-5500136', 2, 3, '2026-01-20 00:00'),
('Fatima Noor', 'fatima.noor', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'fatima.noor@smartcars.pk', '0300-5500143', 2, 3, '2026-01-23 00:00'),
('Zain Abbas', 'zain.abbas', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'zain.abbas@smartcars.pk', '0300-5500150', 2, 4, '2026-01-26 00:00'),
('Maryam Javed', 'maryam.javed', '$2b$10$7EjOUe15edKR/33ELFSRput7YwKPOk9vUyxHpwfi9C.FFrXWM9ywq', 'maryam.javed@smartcars.pk', '0300-5500157', 2, 5, '2026-01-29 00:00'),
('Imran Qureshi', 'imran.qureshi', '$2b$10$b.8hw.7O2oOODxBu8cEAjOSVmJUSa4Rsmp1wa0RO2seclbzEG45MK', 'imran.qureshi@smartcars.pk', '0300-5500164', 3, 1, '2026-02-01 00:00'),
('Kashif Raza', 'kashif.raza', '$2b$10$b.8hw.7O2oOODxBu8cEAjOSVmJUSa4Rsmp1wa0RO2seclbzEG45MK', 'kashif.raza@smartcars.pk', '0300-5500171', 3, 3, '2026-02-04 00:00'),
('Nadia Hussain', 'nadia.hussain', '$2b$10$/B7cYqGtqvwU3Aotqmc4teHpAhF0k8U5k/NmAsZvngnQ41QKb6ewi', 'nadia.hussain@smartcars.pk', '0300-5500178', 4, 1, '2026-02-07 00:00'),
('Faisal Mehmood', 'faisal.mehmood', '$2b$10$/B7cYqGtqvwU3Aotqmc4teHpAhF0k8U5k/NmAsZvngnQ41QKb6ewi', 'faisal.mehmood@smartcars.pk', '0300-5500185', 4, 2, '2026-02-10 00:00'),
('Saad Akhtar', 'saad.akhtar', '$2b$10$0ADTq9Pa7UzDJ/ZUXGzaBO36Cx4I4CYp1GIxL0eYaRojvR.dcjLGK', 'saad.akhtar@smartcars.pk', '0300-5500192', 5, 1, '2026-02-13 00:00'),
('Hina Pervaiz', 'hina.pervaiz', '$2b$10$0ADTq9Pa7UzDJ/ZUXGzaBO36Cx4I4CYp1GIxL0eYaRojvR.dcjLGK', 'hina.pervaiz@smartcars.pk', '0300-5500199', 5, 2, '2026-02-16 00:00');
GO

-- users who work as sales consultants
INSERT INTO Sales_Consultants (UserID, Specialization, ConsultantStatus, DiscountLimit, HireDate) VALUES
(2, 'New Cars', 'Assigned', 50000, '2025-03-01'),
(3, 'Car Financing', 'Assigned', 75000, '2025-04-01'),
(4, 'New Cars', 'Assigned', 50000, '2025-05-01'),
(5, 'Used Cars', 'Assigned', 50000, '2025-06-01'),
(6, 'New Cars', 'Assigned', 50000, '2025-07-01'),
(7, 'Commercial Vehicles', 'Busy', 50000, '2025-08-01'),
(8, 'Used Cars', 'Busy', 50000, '2025-09-01'),
(9, 'New Cars', 'Assigned', 50000, '2025-10-01');
GO

-- car models
INSERT INTO Car_Models (Make, ModelName, Variant, BodyType, FuelType, EngineCC) VALUES
('Toyota', 'Corolla', 'Altis 1.6', 'Sedan', 'Petrol', 1600),
('Toyota', 'Corolla', 'GLi 1.3', 'Sedan', 'Petrol', 1300),
('Toyota', 'Yaris', 'ATIV X 1.5', 'Sedan', 'Petrol', 1500),
('Toyota', 'Fortuner', 'Legender 2.8', 'SUV', 'Diesel', 2800),
('Honda', 'Civic', 'Oriel 1.5 Turbo', 'Sedan', 'Petrol', 1500),
('Honda', 'City', 'Aspire 1.5', 'Sedan', 'Petrol', 1500),
('Honda', 'HR-V', 'VTi-S', 'Crossover', 'Petrol', 1500),
('Suzuki', 'Alto', 'VXL AGS', 'Hatchback', 'Petrol', 660),
('Suzuki', 'Cultus', 'VXL', 'Hatchback', 'Petrol', 1000),
('Suzuki', 'Swift', 'GLX CVT', 'Hatchback', 'Petrol', 1200),
('KIA', 'Sportage', 'Alpha', 'SUV', 'Petrol', 2000),
('KIA', 'Picanto', '1.0 AT', 'Hatchback', 'Petrol', 1000),
('Hyundai', 'Tucson', 'AWD Ultimate', 'SUV', 'Petrol', 2000),
('Toyota', 'Hilux', 'Revo V 2.8', 'Pickup', 'Diesel', 2800);
GO

-- cars in stock
INSERT INTO Vehicles (CarModelID, BranchID, VIN, Colour, ManufactureYear, Mileage, PurchaseCost, SellingPrice, VehicleCondition, VehicleStatus, TradeInValue, StockInDate) VALUES
(1, 1, 'MR0CO358403967001', 'Crystal Pearl', 2026, 0, 6340000, 6900000, 'New', 'Available', NULL, '2026-11-04'),
(1, 1, 'MR0CO258610401483', 'Crystal Pearl', 2026, 0, 6450000, 6900000, 'New', 'Reserved', NULL, '2026-10-14'),
(2, 1, 'MR0CO640429788277', 'Burgundy Red', 2026, 0, 5430000, 5900000, 'New', 'Available', NULL, '2026-09-19'),
(5, 1, 'MRHCI273887493642', 'Super White', 2026, 0, 8460000, 9400000, 'New', 'Available', NULL, '2026-06-10'),
(5, 1, 'MRHCI120882145709', 'Urban Titanium', 2026, 0, 8620000, 9400000, 'New', 'Delivered', NULL, '2026-11-16'),
(6, 1, 'MRHCI356515336977', 'Graphite Grey', 2026, 0, 5080000, 5600000, 'New', 'Available', NULL, '2026-08-12'),
(8, 1, 'MA3AL425774892768', 'Crystal Pearl', 2026, 0, 3000000, 3200000, 'New', 'Available', NULL, '2026-11-03'),
(9, 1, 'MA3CU386767897049', 'Crystal Pearl', 2026, 0, 3700000, 4100000, 'New', 'Available', NULL, '2026-08-10'),
(11, 1, 'KNASP166583545987', 'Burgundy Red', 2026, 0, 8410000, 9000000, 'New', 'Available', NULL, '2026-11-19'),
(4, 1, 'MR0FO037096943133', 'Graphite Grey', 2026, 0, 16340000, 17500000, 'New', 'Available', NULL, '2026-08-15'),
(1, 2, 'MR0CO110597658153', 'Crystal Pearl', 2026, 0, 6320000, 6900000, 'New', 'Available', NULL, '2026-10-16'),
(3, 2, 'MR0YA138278755809', 'Urban Titanium', 2026, 0, 4950000, 5400000, 'New', 'Sold', NULL, '2026-10-16'),
(5, 2, 'MRHCI295721207795', 'Crystal Pearl', 2026, 0, 8770000, 9400000, 'New', 'Available', NULL, '2026-09-17'),
(7, 2, 'MRHHR896988001205', 'Silver Metallic', 2026, 0, 8280000, 9200000, 'New', 'Available', NULL, '2026-07-02'),
(10, 2, 'MA3SW787228986779', 'Burgundy Red', 2026, 0, 4230000, 4600000, 'New', 'Available', NULL, '2026-06-20'),
(12, 2, 'KNAPI527240375402', 'Silver Metallic', 2026, 0, 3530000, 3900000, 'New', 'Available', NULL, '2026-06-15'),
(13, 2, 'KMHTU528292185567', 'Crystal Pearl', 2026, 0, 10670000, 11500000, 'New', 'Delivered', NULL, '2026-08-18'),
(6, 2, 'MRHCI746166329431', 'Crystal Pearl', 2026, 0, 5260000, 5600000, 'New', 'Reserved', NULL, '2026-11-17'),
(1, 3, 'MR0CO536985286947', 'Attitude Black', 2026, 0, 6430000, 6900000, 'New', 'Available', NULL, '2026-09-07'),
(2, 3, 'MR0CO921797394069', 'Super White', 2026, 0, 5370000, 5900000, 'New', 'Delivered', NULL, '2026-07-20'),
(4, 3, 'MR0FO516637225074', 'Attitude Black', 2026, 0, 16310000, 17500000, 'New', 'Available', NULL, '2026-08-07'),
(6, 3, 'MRHCI771326377552', 'Crystal Pearl', 2026, 0, 5140000, 5600000, 'New', 'Sold', NULL, '2026-09-14'),
(8, 3, 'MA3AL738245369008', 'Urban Titanium', 2026, 0, 2990000, 3200000, 'New', 'Available', NULL, '2026-08-11'),
(10, 3, 'MA3SW120861271908', 'Burgundy Red', 2026, 0, 4220000, 4600000, 'New', 'Available', NULL, '2026-10-09'),
(14, 3, 'MR0HI211714290997', 'Urban Titanium', 2026, 0, 14080000, 15000000, 'New', 'Available', NULL, '2026-11-16'),
(11, 3, 'KNASP082757337790', 'Attitude Black', 2026, 0, 8330000, 9000000, 'New', 'Available', NULL, '2026-08-04'),
(9, 3, 'MA3CU831174496668', 'Silver Metallic', 2026, 0, 3830000, 4100000, 'New', 'Available', NULL, '2026-09-01'),
(2, 4, 'MR0CO010395861254', 'Crystal Pearl', 2026, 0, 5410000, 5900000, 'New', 'Delivered', NULL, '2026-06-20'),
(6, 4, 'MRHCI228157583594', 'Crystal Pearl', 2026, 0, 5090000, 5600000, 'New', 'Available', NULL, '2026-06-18'),
(8, 4, 'MA3AL306165340652', 'Burgundy Red', 2026, 0, 2960000, 3200000, 'New', 'Available', NULL, '2026-08-05'),
(9, 4, 'MA3CU353619421573', 'Crystal Pearl', 2026, 0, 3790000, 4100000, 'New', 'Reserved', NULL, '2026-09-05'),
(12, 4, 'KNAPI257157344530', 'Silver Metallic', 2026, 0, 3580000, 3900000, 'New', 'Available', NULL, '2026-10-17'),
(1, 5, 'MR0CO101442774963', 'Silver Metallic', 2026, 0, 6320000, 6900000, 'New', 'Reserved', NULL, '2026-07-19'),
(6, 5, 'MRHCI565365059775', 'Urban Titanium', 2026, 0, 5130000, 5600000, 'New', 'Available', NULL, '2026-07-17'),
(8, 5, 'MA3AL228214007304', 'Super White', 2026, 0, 2920000, 3200000, 'New', 'Delivered', NULL, '2026-09-03'),
(10, 5, 'MA3SW925048689568', 'Graphite Grey', 2026, 0, 4200000, 4600000, 'New', 'Available', NULL, '2026-06-01'),
(5, 1, 'MRHCI531883141906', 'Graphite Grey', 2022, 48000, 6530000, 7160000, 'Used', 'Delivered', NULL, '2026-06-16'),
(6, 2, 'MRHCI525176096597', 'Silver Metallic', 2021, 62000, 4130000, 4440000, 'Used', 'Available', NULL, '2026-10-17'),
(9, 4, 'MA3CU487630366454', 'Silver Metallic', 2020, 71000, 3010000, 3280000, 'Trade-In', 'Available', 3010000, '2026-11-03'),
(1, 3, 'MR0CO450437531527', 'Silver Metallic', 2021, 55000, 4620000, 4990000, 'Trade-In', 'Available', 4620000, '2026-06-18');
GO

-- customers
INSERT INTO Customers (FullName, CNIC, Phone, Email, Address, City, RegisteredAt) VALUES
('Ali Raza', '35000-1000000-0', '0345-1000000', NULL, 'House 10, Street 1, Lahore', 'Lahore', '2026-08-01 10:00'),
('Sara Khan', '36211-1734521-1', '0300-1271828', 'sara.khan@gmail.com', 'House 13, Street 2, Islamabad', 'Islamabad', '2026-08-04 11:00'),
('Ahmed Nawaz', '37422-2469042-2', '0303-1543656', 'ahmed.nawaz@gmail.com', 'House 16, Street 3, Karachi', 'Karachi', '2026-08-07 12:00'),
('Zainab Ali', '38633-3203563-3', '0345-1815484', NULL, 'House 19, Street 4, Rawalpindi', 'Rawalpindi', '2026-08-10 13:00'),
('Muhammad Asif', '39844-3938084-4', '0345-2087312', 'muhammad.asif@gmail.com', 'House 22, Street 5, Faisalabad', 'Faisalabad', '2026-08-13 14:00'),
('Rabia Siddiqui', '36055-4672605-5', '0333-2359140', 'rabia.siddiqui@gmail.com', 'House 25, Street 6, Lahore', 'Lahore', '2026-08-16 15:00'),
('Hassan Mirza', '37266-5407126-6', '0301-2630968', NULL, 'House 28, Street 7, Islamabad', 'Islamabad', '2026-08-19 16:00'),
('Iqra Shahid', '38477-6141647-7', '0303-2902796', 'iqra.shahid@gmail.com', 'House 31, Street 8, Karachi', 'Karachi', '2026-08-22 10:00'),
('Omer Farooq', '39688-6876168-8', '0333-3174624', 'omer.farooq@gmail.com', 'House 34, Street 9, Rawalpindi', 'Rawalpindi', '2026-08-25 11:00'),
('Mehwish Anwar', '40899-7610689-9', '0333-3446452', NULL, 'House 37, Street 10, Faisalabad', 'Faisalabad', '2026-08-28 12:00'),
('Tahir Mahmood', '37110-8345210-0', '0300-3718280', 'tahir.mahmood@gmail.com', 'House 40, Street 11, Lahore', 'Lahore', '2026-08-31 13:00'),
('Amna Riaz', '38321-9079731-1', '0301-3990108', 'amna.riaz@gmail.com', 'House 43, Street 12, Islamabad', 'Islamabad', '2026-09-03 14:00'),
('Junaid Akram', '39532-9814252-2', '0333-4261936', NULL, 'House 46, Street 1, Karachi', 'Karachi', '2026-09-06 15:00'),
('Sadia Batool', '40743-1548774-3', '0321-4533764', 'sadia.batool@gmail.com', 'House 49, Street 2, Rawalpindi', 'Rawalpindi', '2026-09-09 16:00'),
('Kamran Haider', '41954-2283295-4', '0301-4805592', 'kamran.haider@gmail.com', 'House 52, Street 3, Faisalabad', 'Faisalabad', '2026-09-12 10:00'),
('Noor Fatima', '38165-3017816-5', '0345-5077420', NULL, 'House 55, Street 4, Lahore', 'Lahore', '2026-09-15 11:00'),
('Waqas Ahmad', '39376-3752337-6', '0321-5349248', 'waqas.ahmad@gmail.com', 'House 58, Street 5, Islamabad', 'Islamabad', '2026-09-18 12:00'),
('Hira Asghar', '40587-4486858-7', '0301-5621076', 'hira.asghar@gmail.com', 'House 61, Street 6, Karachi', 'Karachi', '2026-09-21 13:00'),
('Shahzaib Khan', '41798-5221379-8', '0301-5892904', NULL, 'House 64, Street 7, Rawalpindi', 'Rawalpindi', '2026-09-24 14:00'),
('Areeba Naveed', '43009-5955900-9', '0333-6164732', 'areeba.naveed@gmail.com', 'House 67, Street 8, Faisalabad', 'Faisalabad', '2026-09-27 15:00'),
('Fahad Butt', '39220-6690421-0', '0345-6436560', 'fahad.butt@gmail.com', 'House 70, Street 9, Lahore', 'Lahore', '2026-09-30 16:00'),
('Kiran Yousaf', '40431-7424942-1', '0301-6708388', NULL, 'House 73, Street 10, Islamabad', 'Islamabad', '2026-10-03 10:00'),
('Adnan Sheikh', '41642-8159463-2', '0303-6980216', 'adnan.sheikh@gmail.com', 'House 76, Street 11, Karachi', 'Karachi', '2026-10-06 11:00'),
('Mahnoor Tariq', '42853-8893984-3', '0302-7252044', 'mahnoor.tariq@gmail.com', 'House 79, Street 12, Rawalpindi', 'Rawalpindi', '2026-10-09 12:00'),
('Saqib Rehman', '44064-9628505-4', '0303-7523872', NULL, 'House 82, Street 1, Faisalabad', 'Faisalabad', '2026-10-12 13:00'),
('Laiba Imtiaz', '40275-1363027-5', '0321-7795700', 'laiba.imtiaz@gmail.com', 'House 85, Street 2, Lahore', 'Lahore', '2026-10-15 14:00'),
('Danish Ali', '41486-2097548-6', '0303-8067528', 'danish.ali@gmail.com', 'House 88, Street 3, Islamabad', 'Islamabad', '2026-10-18 15:00'),
('Fiza Kamal', '42697-2832069-7', '0345-8339356', NULL, 'House 91, Street 4, Karachi', 'Karachi', '2026-10-21 16:00'),
('Arslan Zafar', '43908-3566590-8', '0300-8611184', 'arslan.zafar@gmail.com', 'House 94, Street 5, Rawalpindi', 'Rawalpindi', '2026-10-24 10:00'),
('Bushra Hameed', '45119-4301111-9', '0303-8883012', 'bushra.hameed@gmail.com', 'House 97, Street 6, Faisalabad', 'Faisalabad', '2026-10-27 11:00');
GO

-- customer inquiries (leads)
INSERT INTO Inquiries (CustomerID, BranchID, CarModelID, ConsultantID, InquiryType, InquirySource, Priority, InquiryStatus, InquiryDate, Notes) VALUES
(1, 1, 5, 2, 'Trade-In', 'Website', 'Cold', 'Delivered', '2026-09-01 14:15', 'Car delivered'),
(2, 2, 13, 4, 'Trade-In', 'Mobile App', 'Cold', 'Delivered', '2026-09-04 16:15', 'Car delivered'),
(3, 3, 2, 5, 'Purchase', 'Call Centre', 'Warm', 'Delivered', '2026-09-07 17:30', 'Car delivered'),
(4, 4, 2, 7, 'Purchase', 'Walk-in', 'Hot', 'Delivered', '2026-09-07 16:30', 'Car delivered'),
(5, 5, 8, 8, 'Test Drive', 'Website', 'Warm', 'Delivered', '2026-09-09 14:15', 'Car delivered'),
(6, 1, 5, 1, 'Purchase', 'Mobile App', 'Warm', 'Delivered', '2026-09-12 18:30', 'Car delivered'),
(7, 2, 3, 3, 'Test Drive', 'Call Centre', 'Hot', 'Booked', '2026-09-14 11:00', 'Booking done'),
(8, 3, 6, 6, 'Purchase', 'Walk-in', 'Hot', 'Booked', '2026-09-17 10:30', 'Booking done'),
(9, 4, 9, 7, 'Purchase', 'Website', 'Hot', 'Booked', '2026-09-18 11:30', 'Booking done'),
(10, 5, 1, 8, 'Purchase', 'Mobile App', 'Hot', 'Booked', '2026-09-20 13:45', 'Booking done'),
(11, 1, 1, 1, 'Purchase', 'Call Centre', 'Hot', 'Booked', '2026-09-21 09:30', 'Booking done'),
(12, 2, 6, 4, 'Trade-In', 'Walk-in', 'Hot', 'Booked', '2026-09-25 18:30', 'Booking done'),
(13, 3, 14, 6, 'Test Drive', 'Website', 'Hot', 'Negotiation', '2026-09-27 18:00', 'Negotiating on price'),
(14, 4, 12, 7, 'Purchase', 'Mobile App', 'Hot', 'Negotiation', '2026-09-27 18:45', 'Negotiating on price'),
(15, 5, 10, 8, 'Test Drive', 'Call Centre', 'Hot', 'Negotiation', '2026-10-01 13:45', 'Negotiating on price'),
(16, 1, 1, 2, 'Test Drive', 'Walk-in', 'Hot', 'Negotiation', '2026-10-03 15:00', 'Negotiating on price'),
(17, 2, 7, 4, 'Test Drive', 'Website', 'Warm', 'Test Drive', '2026-10-05 10:30', 'Test drive requested'),
(18, 3, 14, 5, 'Test Drive', 'Mobile App', 'Hot', 'Test Drive', '2026-10-05 17:30', 'Test drive requested'),
(19, 4, 12, 7, 'Test Drive', 'Call Centre', 'Hot', 'Test Drive', '2026-10-07 11:00', 'Test drive requested'),
(20, 5, 6, 8, 'Test Drive', 'Walk-in', 'Cold', 'Test Drive', '2026-10-11 14:30', 'Test drive requested'),
(21, 1, 5, 2, 'Purchase', 'Website', 'Cold', 'Contacted', '2026-10-12 15:45', 'Called customer, interested'),
(22, 2, 6, 3, 'Trade-In', 'Mobile App', 'Warm', 'Contacted', '2026-10-13 11:15', 'Called customer, interested'),
(23, 3, 9, 5, 'Test Drive', 'Call Centre', 'Cold', 'Contacted', '2026-10-15 12:00', 'Called customer, interested'),
(24, 4, 8, 7, 'Purchase', 'Walk-in', 'Hot', 'Contacted', '2026-10-18 14:15', 'Called customer, interested'),
(25, 5, 10, NULL, 'Purchase', 'Website', 'Hot', 'New', '2026-10-20 17:30', 'Customer asked for price list'),
(26, 1, 6, 1, 'Trade-In', 'Mobile App', 'Warm', 'New', '2026-10-22 09:15', 'Customer asked for price list'),
(27, 2, 5, NULL, 'Purchase', 'Call Centre', 'Warm', 'New', '2026-10-25 13:30', 'Customer asked for price list'),
(28, 3, 8, 6, 'Purchase', 'Walk-in', 'Warm', 'New', '2026-10-26 16:45', 'Customer asked for price list'),
(29, 4, 12, NULL, 'Purchase', 'Website', 'Warm', 'New', '2026-10-28 11:45', 'Customer asked for price list'),
(30, 5, 10, 8, 'Test Drive', 'Mobile App', 'Warm', 'Lost', '2026-10-29 11:00', 'Customer bought from another dealer'),
(1, 1, 5, 1, 'Test Drive', 'Call Centre', 'Hot', 'Lost', '2026-11-02 10:00', 'Customer bought from another dealer'),
(2, 2, 10, 3, 'Purchase', 'Walk-in', 'Warm', 'Lost', '2026-11-03 17:15', 'Customer bought from another dealer'),
(1, 1, NULL, 2, 'Service Appointment', 'Website', 'Warm', 'Contacted', '2026-11-10 11:00', 'Periodic maintenance service'),
(3, 3, NULL, 6, 'Service Appointment', 'Mobile App', 'Warm', 'Contacted', '2026-11-13 11:00', 'Periodic maintenance service'),
(8, 3, NULL, NULL, 'Service Appointment', 'Call Centre', 'Warm', 'New', '2026-11-16 11:00', 'Periodic maintenance service'),
(12, 2, NULL, NULL, 'Service Appointment', 'Walk-in', 'Warm', 'New', '2026-11-19 11:00', 'Periodic maintenance service');
GO

-- consultant follow-up activities on the leads
INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, ActivityDate, Notes) VALUES
(2, 1, 'Assigned', '2026-09-01 15:02', 'Lead assigned to consultant'),
(2, 1, 'Call', '2026-09-03 04:02', 'First call to customer'),
(2, 1, 'Test Drive', '2026-09-03 16:02', 'Test drive done'),
(2, 1, 'Negotiation', '2026-09-04 10:02', 'Discussed final price'),
(2, 1, 'Closed', '2026-09-04 21:02', 'Lead closed'),
(4, 2, 'Assigned', '2026-09-04 16:48', 'Lead assigned to consultant'),
(4, 2, 'Call', '2026-09-05 15:48', 'First call to customer'),
(4, 2, 'Test Drive', '2026-09-07 01:48', 'Test drive done'),
(4, 2, 'Negotiation', '2026-09-07 10:48', 'Discussed final price'),
(4, 2, 'Closed', '2026-09-07 17:48', 'Lead closed'),
(5, 3, 'Assigned', '2026-09-07 18:38', 'Lead assigned to consultant'),
(5, 3, 'Call', '2026-09-08 13:38', 'First call to customer'),
(5, 3, 'Test Drive', '2026-09-09 11:38', 'Test drive done'),
(5, 3, 'Negotiation', '2026-09-09 21:38', 'Discussed final price'),
(5, 3, 'Closed', '2026-09-10 22:38', 'Lead closed'),
(7, 4, 'Assigned', '2026-09-07 17:50', 'Lead assigned to consultant'),
(7, 4, 'Call', '2026-09-09 03:50', 'First call to customer'),
(7, 4, 'Test Drive', '2026-09-09 13:50', 'Test drive done'),
(7, 4, 'Negotiation', '2026-09-11 03:50', 'Discussed final price'),
(7, 4, 'Closed', '2026-09-12 15:50', 'Lead closed'),
(8, 5, 'Assigned', '2026-09-09 15:06', 'Lead assigned to consultant'),
(8, 5, 'Call', '2026-09-10 16:06', 'First call to customer'),
(8, 5, 'Test Drive', '2026-09-12 00:06', 'Test drive done'),
(8, 5, 'Negotiation', '2026-09-13 16:06', 'Discussed final price'),
(8, 5, 'Closed', '2026-09-14 17:06', 'Lead closed'),
(1, 6, 'Assigned', '2026-09-12 19:00', 'Lead assigned to consultant'),
(1, 6, 'Call', '2026-09-13 02:00', 'First call to customer'),
(1, 6, 'Test Drive', '2026-09-13 10:00', 'Test drive done'),
(1, 6, 'Negotiation', '2026-09-14 20:00', 'Discussed final price'),
(1, 6, 'Closed', '2026-09-15 18:00', 'Lead closed'),
(3, 7, 'Assigned', '2026-09-14 11:53', 'Lead assigned to consultant'),
(3, 7, 'Call', '2026-09-15 04:53', 'First call to customer'),
(3, 7, 'Test Drive', '2026-09-15 17:53', 'Test drive done'),
(3, 7, 'Negotiation', '2026-09-16 16:53', 'Discussed final price'),
(3, 7, 'Closed', '2026-09-17 22:53', 'Lead closed'),
(6, 8, 'Assigned', '2026-09-17 11:54', 'Lead assigned to consultant'),
(6, 8, 'Call', '2026-09-19 01:54', 'First call to customer'),
(6, 8, 'Test Drive', '2026-09-20 01:54', 'Test drive done'),
(6, 8, 'Negotiation', '2026-09-21 00:54', 'Discussed final price'),
(6, 8, 'Closed', '2026-09-22 10:54', 'Lead closed'),
(7, 9, 'Assigned', '2026-09-18 12:41', 'Lead assigned to consultant'),
(7, 9, 'Call', '2026-09-19 11:41', 'First call to customer'),
(7, 9, 'Test Drive', '2026-09-20 01:41', 'Test drive done'),
(7, 9, 'Negotiation', '2026-09-20 16:41', 'Discussed final price'),
(7, 9, 'Closed', '2026-09-22 00:41', 'Lead closed'),
(8, 10, 'Assigned', '2026-09-20 14:33', 'Lead assigned to consultant'),
(8, 10, 'Call', '2026-09-21 15:33', 'First call to customer'),
(8, 10, 'Test Drive', '2026-09-22 16:33', 'Test drive done'),
(8, 10, 'Negotiation', '2026-09-23 21:33', 'Discussed final price'),
(8, 10, 'Closed', '2026-09-25 13:33', 'Lead closed'),
(1, 11, 'Assigned', '2026-09-21 10:38', 'Lead assigned to consultant'),
(1, 11, 'Call', '2026-09-22 02:38', 'First call to customer'),
(1, 11, 'Test Drive', '2026-09-22 14:38', 'Test drive done'),
(1, 11, 'Negotiation', '2026-09-23 21:38', 'Discussed final price'),
(1, 11, 'Closed', '2026-09-25 12:38', 'Lead closed'),
(4, 12, 'Assigned', '2026-09-25 19:06', 'Lead assigned to consultant'),
(4, 12, 'Call', '2026-09-27 01:06', 'First call to customer'),
(4, 12, 'Test Drive', '2026-09-27 21:06', 'Test drive done'),
(4, 12, 'Negotiation', '2026-09-28 21:06', 'Discussed final price'),
(4, 12, 'Closed', '2026-09-29 07:06', 'Lead closed'),
(6, 13, 'Assigned', '2026-09-27 19:00', 'Lead assigned to consultant'),
(6, 13, 'Call', '2026-09-28 15:00', 'First call to customer'),
(6, 13, 'Test Drive', '2026-09-29 22:00', 'Test drive done'),
(6, 13, 'Negotiation', '2026-09-30 17:00', 'Discussed final price'),
(7, 14, 'Assigned', '2026-09-27 19:23', 'Lead assigned to consultant'),
(7, 14, 'Call', '2026-09-29 08:23', 'First call to customer'),
(7, 14, 'Test Drive', '2026-09-30 04:23', 'Test drive done'),
(7, 14, 'Negotiation', '2026-09-30 21:23', 'Discussed final price'),
(8, 15, 'Assigned', '2026-10-01 14:47', 'Lead assigned to consultant'),
(8, 15, 'Call', '2026-10-02 02:47', 'First call to customer'),
(8, 15, 'Test Drive', '2026-10-03 16:47', 'Test drive done'),
(8, 15, 'Negotiation', '2026-10-04 02:47', 'Discussed final price'),
(2, 16, 'Assigned', '2026-10-03 15:54', 'Lead assigned to consultant'),
(2, 16, 'Call', '2026-10-04 12:54', 'First call to customer'),
(2, 16, 'Test Drive', '2026-10-06 03:54', 'Test drive done'),
(2, 16, 'Negotiation', '2026-10-07 11:54', 'Discussed final price'),
(4, 17, 'Assigned', '2026-10-05 11:41', 'Lead assigned to consultant'),
(4, 17, 'Call', '2026-10-06 15:41', 'First call to customer'),
(4, 17, 'Test Drive', '2026-10-06 19:41', 'Test drive done'),
(5, 18, 'Assigned', '2026-10-05 19:00', 'Lead assigned to consultant'),
(5, 18, 'Call', '2026-10-06 19:00', 'First call to customer'),
(5, 18, 'Test Drive', '2026-10-08 00:00', 'Test drive done'),
(7, 19, 'Assigned', '2026-10-07 12:03', 'Lead assigned to consultant'),
(7, 19, 'Call', '2026-10-07 21:03', 'First call to customer'),
(7, 19, 'Test Drive', '2026-10-09 07:03', 'Test drive done'),
(8, 20, 'Assigned', '2026-10-11 15:59', 'Lead assigned to consultant'),
(8, 20, 'Call', '2026-10-13 03:59', 'First call to customer'),
(8, 20, 'Test Drive', '2026-10-13 19:59', 'Test drive done'),
(2, 21, 'Assigned', '2026-10-12 16:59', 'Lead assigned to consultant'),
(2, 21, 'Call', '2026-10-13 17:59', 'First call to customer'),
(3, 22, 'Assigned', '2026-10-13 12:17', 'Lead assigned to consultant'),
(3, 22, 'Call', '2026-10-13 18:17', 'First call to customer'),
(5, 23, 'Assigned', '2026-10-15 13:11', 'Lead assigned to consultant'),
(5, 23, 'Call', '2026-10-16 03:11', 'First call to customer'),
(7, 24, 'Assigned', '2026-10-18 14:36', 'Lead assigned to consultant'),
(7, 24, 'Call', '2026-10-19 10:36', 'First call to customer'),
(1, 26, 'Assigned', '2026-10-22 10:07', 'Lead assigned to consultant'),
(6, 28, 'Assigned', '2026-10-26 17:21', 'Lead assigned to consultant'),
(8, 30, 'Assigned', '2026-10-29 12:02', 'Lead assigned to consultant'),
(8, 30, 'Call', '2026-10-31 04:02', 'First call to customer'),
(8, 30, 'Follow Up', '2026-11-01 09:02', 'Follow up call'),
(8, 30, 'Closed', '2026-11-02 18:02', 'Lead closed'),
(1, 31, 'Assigned', '2026-11-02 11:21', 'Lead assigned to consultant'),
(1, 31, 'Call', '2026-11-03 11:21', 'First call to customer'),
(1, 31, 'Follow Up', '2026-11-03 14:21', 'Follow up call'),
(1, 31, 'Closed', '2026-11-03 19:21', 'Lead closed'),
(3, 32, 'Assigned', '2026-11-03 18:03', 'Lead assigned to consultant'),
(3, 32, 'Call', '2026-11-04 04:03', 'First call to customer'),
(3, 32, 'Follow Up', '2026-11-05 00:03', 'Follow up call'),
(3, 32, 'Closed', '2026-11-05 23:03', 'Lead closed'),
(2, 33, 'Assigned', '2026-11-10 11:22', 'Lead assigned to consultant'),
(2, 33, 'Call', '2026-11-11 03:22', 'Confirmed service appointment'),
(6, 34, 'Assigned', '2026-11-13 12:18', 'Lead assigned to consultant'),
(6, 34, 'Call', '2026-11-14 23:18', 'Confirmed service appointment');
GO

-- test drives
INSERT INTO Test_Drives (InquiryID, VehicleID, ScheduledAt, TestDriveStatus, Feedback) VALUES
(1, 5, '2026-09-04 15:15', 'Completed', 'Smooth drive, asked about mileage'),
(2, 17, '2026-09-07 17:15', 'Completed', 'Happy with performance'),
(3, 20, '2026-09-10 18:30', 'Completed', 'Happy with performance'),
(4, 28, '2026-09-10 17:30', 'Completed', 'Smooth drive, asked about mileage'),
(5, 35, '2026-09-12 15:15', 'Completed', 'Liked the drive and comfort'),
(6, 37, '2026-09-15 19:30', 'Completed', 'Happy with performance'),
(7, 12, '2026-09-17 12:00', 'Completed', 'Happy with performance'),
(8, 22, '2026-09-20 11:30', 'Completed', 'Liked the drive and comfort'),
(9, 31, '2026-09-21 12:30', 'Completed', 'Happy with performance'),
(10, 33, '2026-09-23 14:45', 'Completed', 'Liked the drive and comfort'),
(11, 2, '2026-09-24 10:30', 'Completed', 'Liked the drive and comfort'),
(12, 18, '2026-09-28 19:30', 'Completed', 'Liked the drive and comfort'),
(13, 25, '2026-09-30 19:00', 'Completed', 'Smooth drive, asked about mileage'),
(14, 32, '2026-09-30 19:45', 'Completed', 'Liked the drive and comfort'),
(15, 36, '2026-10-04 14:45', 'Completed', 'Smooth drive, asked about mileage'),
(16, 1, '2026-10-06 16:00', 'Completed', 'Liked the drive and comfort'),
(17, 14, '2026-11-26 11:00', 'Scheduled', NULL),
(18, 25, '2026-11-27 11:00', 'Scheduled', NULL),
(19, 32, '2026-11-28 11:00', 'Scheduled', NULL),
(20, 34, '2026-11-25 11:00', 'Scheduled', NULL),
(30, 36, '2026-11-01 12:00', 'Completed', 'Happy with performance'),
(31, 4, '2026-11-05 11:00', 'Completed', 'Happy with performance'),
(32, 15, '2026-11-06 18:15', 'Completed', 'Liked the drive and comfort');
GO

-- bookings
INSERT INTO Bookings (InquiryID, VehicleID, BookingDate, SalePrice, DiscountAmount, BookingStatus, DeliveryDate) VALUES
(1, 5, '2026-09-11 16:15', 9400000, 25000, 'Completed', '2026-09-22'),
(2, 17, '2026-09-10 18:15', 11500000, 0, 'Completed', '2026-09-19'),
(3, 20, '2026-09-15 19:30', 5900000, 25000, 'Completed', '2026-09-26'),
(4, 28, '2026-09-15 18:30', 5900000, 0, 'Completed', '2026-09-28'),
(5, 35, '2026-09-16 16:15', 3200000, 0, 'Completed', '2026-09-30'),
(6, 37, '2026-09-21 20:30', 7160000, 25000, 'Completed', '2026-09-30'),
(7, 12, '2026-09-24 13:00', 5400000, 0, 'Confirmed', NULL),
(8, 22, '2026-09-24 12:30', 5600000, 25000, 'Confirmed', NULL),
(9, 31, '2026-09-28 13:30', 4100000, 150000, 'Confirmed', NULL),
(10, 33, '2026-09-27 15:45', 6900000, 0, 'Confirmed', NULL),
(11, 2, '2026-09-27 11:30', 6900000, 0, 'Confirmed', NULL),
(12, 18, '2026-10-03 20:30', 5600000, 0, 'Confirmed', NULL),
(30, 36, '2026-11-06 13:00', 4600000, 25000, 'Cancelled', NULL);
GO

-- payments of the bookings
INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod, BankName, ReferenceNo, PaymentDate) VALUES
(2, 2300000, 'Advance', 'Bank Transfer', 'MCB Bank', 'TRX968604621', '2026-09-10 21:15'),
(1, 1870000, 'Advance', 'Bank Transfer', 'Bank Alfalah', 'TRX372572358', '2026-09-11 19:15'),
(2, 9200000, 'Remaining', 'Installments', 'MCB Bank', 'TRX313389115', '2026-09-15 18:15'),
(4, 590000, 'Advance', 'Bank Transfer', 'Bank Alfalah', 'TRX393813121', '2026-09-15 21:30'),
(3, 1170000, 'Advance', 'Cash', NULL, NULL, '2026-09-15 22:30'),
(1, 7505000, 'Remaining', 'Bank Transfer', 'UBL', 'TRX886135614', '2026-09-16 16:15'),
(5, 320000, 'Advance', 'Cash', NULL, NULL, '2026-09-16 19:15'),
(4, 5310000, 'Remaining', 'Bank Leasing', 'MCB Bank', 'LEASE-38612', '2026-09-20 18:30'),
(3, 4705000, 'Remaining', 'Bank Transfer', 'UBL', 'TRX158183559', '2026-09-20 19:30'),
(5, 2880000, 'Remaining', 'Installments', 'MCB Bank', 'TRX169314647', '2026-09-21 16:15'),
(6, 1420000, 'Advance', 'Cash', NULL, NULL, '2026-09-21 23:30'),
(8, 830000, 'Advance', 'Bank Transfer', 'UBL', 'TRX832352622', '2026-09-24 15:30'),
(7, 1080000, 'Advance', 'Bank Transfer', 'UBL', 'TRX922322470', '2026-09-24 16:00'),
(6, 5715000, 'Remaining', 'Bank Leasing', 'Bank Alfalah', 'LEASE-90794', '2026-09-26 20:30'),
(11, 1030000, 'Advance', 'Cash', NULL, NULL, '2026-09-27 14:30'),
(10, 1030000, 'Advance', 'Bank Transfer', 'Meezan Bank', 'TRX647215487', '2026-09-27 18:45'),
(9, 590000, 'Advance', 'Bank Transfer', 'UBL', 'TRX739768217', '2026-09-28 16:30'),
(8, 4745000, 'Remaining', 'Installments', 'Bank Alfalah', 'TRX625311624', '2026-09-29 12:30'),
(7, 4320000, 'Remaining', 'Bank Leasing', 'Bank Alfalah', 'LEASE-54513', '2026-09-29 13:00'),
(12, 1120000, 'Advance', 'Bank Transfer', 'Bank Alfalah', 'TRX294519951', '2026-10-03 23:30'),
(13, 450000, 'Advance', 'Cash', NULL, NULL, '2026-11-06 16:00'),
(13, 450000, 'Refund', 'Bank Transfer', 'Meezan Bank', 'TRX703488905', '2026-11-15 13:00');
GO

-- one invoice for each payment
INSERT INTO Invoices (PaymentID, InvoiceNumber, InvoiceDate) VALUES
(1, 'INV-2026-0001', '2026-09-10 21:20'),
(2, 'INV-2026-0002', '2026-09-11 19:20'),
(3, 'INV-2026-0003', '2026-09-15 18:20'),
(4, 'INV-2026-0004', '2026-09-15 21:35'),
(5, 'INV-2026-0005', '2026-09-15 22:35'),
(6, 'INV-2026-0006', '2026-09-16 16:20'),
(7, 'INV-2026-0007', '2026-09-16 19:20'),
(8, 'INV-2026-0008', '2026-09-20 18:35'),
(9, 'INV-2026-0009', '2026-09-20 19:35'),
(10, 'INV-2026-0010', '2026-09-21 16:20'),
(11, 'INV-2026-0011', '2026-09-21 23:35'),
(12, 'INV-2026-0012', '2026-09-24 15:35'),
(13, 'INV-2026-0013', '2026-09-24 16:05'),
(14, 'INV-2026-0014', '2026-09-26 20:35'),
(15, 'INV-2026-0015', '2026-09-27 14:35'),
(16, 'INV-2026-0016', '2026-09-27 18:50'),
(17, 'INV-2026-0017', '2026-09-28 16:35'),
(18, 'INV-2026-0018', '2026-09-29 12:35'),
(19, 'INV-2026-0019', '2026-09-29 13:05'),
(20, 'INV-2026-0020', '2026-10-03 23:35'),
(21, 'INV-2026-0021', '2026-11-06 16:05');
GO

-- branch expenses
INSERT INTO Expenses (BranchID, Category, Amount, ExpenseDate, Description) VALUES
(1, 'Transport', 112000, '2026-09-14', 'Car carrier transport charges'),
(1, 'Commission', 65000, '2026-09-21', 'Monthly staff sales commission'),
(1, 'Workshop', 147000, '2026-09-02', 'Workshop tools and consumables'),
(2, 'Workshop', 81000, '2026-09-18', 'Workshop tools and consumables'),
(2, 'Transport', 57000, '2026-09-08', 'Car carrier transport charges'),
(2, 'Procurement', 5062000, '2026-09-10', 'Vehicle procurement from manufacturer'),
(3, 'Workshop', 111000, '2026-09-12', 'Workshop tools and consumables'),
(3, 'Transport', 90000, '2026-09-22', 'Car carrier transport charges'),
(3, 'Commission', 50000, '2026-09-21', 'Monthly staff sales commission'),
(4, 'Utilities', 72000, '2026-09-19', 'Electricity and gas bills'),
(4, 'Transport', 138000, '2026-09-06', 'Car carrier transport charges'),
(5, 'Transport', 151000, '2026-09-27', 'Car carrier transport charges'),
(5, 'Utilities', 112000, '2026-09-03', 'Electricity and gas bills'),
(1, 'Procurement', 5734000, '2026-10-07', 'Vehicle procurement from manufacturer'),
(1, 'Commission', 34000, '2026-10-19', 'Monthly staff sales commission'),
(1, 'Transport', 137000, '2026-10-06', 'Car carrier transport charges'),
(2, 'Workshop', 113000, '2026-10-26', 'Workshop tools and consumables'),
(2, 'Transport', 65000, '2026-10-06', 'Car carrier transport charges'),
(2, 'Procurement', 3362000, '2026-10-21', 'Vehicle procurement from manufacturer'),
(3, 'Workshop', 56000, '2026-10-13', 'Workshop tools and consumables'),
(3, 'Procurement', 5496000, '2026-10-04', 'Vehicle procurement from manufacturer'),
(3, 'Transport', 105000, '2026-10-25', 'Car carrier transport charges'),
(4, 'Workshop', 138000, '2026-10-06', 'Workshop tools and consumables'),
(4, 'Transport', 140000, '2026-10-03', 'Car carrier transport charges'),
(5, 'Workshop', 36000, '2026-10-13', 'Workshop tools and consumables'),
(5, 'Procurement', 4137000, '2026-10-24', 'Vehicle procurement from manufacturer'),
(1, 'Commission', 35000, '2026-11-08', 'Monthly staff sales commission'),
(1, 'Utilities', 129000, '2026-11-04', 'Electricity and gas bills'),
(1, 'Procurement', 3402000, '2026-11-15', 'Vehicle procurement from manufacturer'),
(2, 'Transport', 71000, '2026-11-17', 'Car carrier transport charges'),
(2, 'Utilities', 77000, '2026-11-07', 'Electricity and gas bills'),
(2, 'Procurement', 3911000, '2026-11-15', 'Vehicle procurement from manufacturer'),
(3, 'Workshop', 114000, '2026-11-11', 'Workshop tools and consumables'),
(3, 'Utilities', 110000, '2026-11-16', 'Electricity and gas bills'),
(3, 'Transport', 170000, '2026-11-19', 'Car carrier transport charges'),
(4, 'Utilities', 67000, '2026-11-08', 'Electricity and gas bills'),
(4, 'Workshop', 118000, '2026-11-05', 'Workshop tools and consumables'),
(5, 'Procurement', 4716000, '2026-11-07', 'Vehicle procurement from manufacturer'),
(5, 'Commission', 32000, '2026-11-08', 'Monthly staff sales commission');
GO

-- spare parts
INSERT INTO Parts (PartNumber, PartName, Category, UnitPrice) VALUES
('TY-OF-1001', 'Oil Filter (Toyota)', 'Spare Part', 1450),
('HN-OF-2001', 'Oil Filter (Honda)', 'Spare Part', 1650),
('SZ-AF-3001', 'Air Filter (Suzuki)', 'Spare Part', 1200),
('TY-BP-1002', 'Front Brake Pads (Corolla)', 'Spare Part', 7800),
('HN-BP-2002', 'Front Brake Pads (Civic)', 'Spare Part', 9500),
('GN-EO-0001', 'Engine Oil 5W-30 (4 Litre)', 'Spare Part', 11500),
('GN-SP-0002', 'Spark Plug (Iridium)', 'Spare Part', 2400),
('GN-BT-0003', 'Battery 12V 55Ah', 'Spare Part', 28500),
('TY-CF-1003', 'Cabin AC Filter (Toyota)', 'Spare Part', 2200),
('GN-WB-0004', 'Wiper Blade Set', 'Spare Part', 3200),
('AC-FM-0001', '7D Floor Mats', 'Accessory', 14500),
('AC-AR-0002', '17 inch Alloy Rims (Set of 4)', 'Accessory', 165000),
('AC-DC-0003', 'Dual Dash Cam with GPS', 'Accessory', 32000),
('AC-SC-0004', 'Leather Seat Covers', 'Accessory', 38000),
('AC-MF-0005', 'Mud Flaps Set', 'Accessory', 4500);
GO

-- parts that are accessories
INSERT INTO Accessories (PartID, AccessoryType, WarrantyMonths) VALUES
(11, 'Floor Mats', 6),
(12, 'Alloy Rims', 12),
(13, 'Dash Cam', 12),
(14, 'Seat Covers', 6),
(15, 'Other', 0);
GO

-- stock of each part in each branch
-- Quantity = opening procurement minus parts issued to service jobs (see Inventory_Transactions)
INSERT INTO Part_Stock (PartID, BranchID, Quantity, ReorderLevel) VALUES
(1, 1, 40, 5),
(1, 2, 6, 5),
(1, 3, 13, 5),
(1, 4, 3, 5),
(1, 5, 9, 5),
(2, 1, 30, 5),
(2, 2, 15, 5),
(2, 3, 40, 5),
(2, 4, 40, 5),
(2, 5, 20, 5),
(3, 1, 20, 5),
(3, 2, 40, 5),
(3, 3, 20, 5),
(3, 4, 25, 5),
(3, 5, 10, 5),
(4, 1, 25, 5),
(4, 2, 30, 5),
(4, 3, 25, 5),
(4, 4, 20, 5),
(4, 5, 20, 5),
(5, 1, 25, 5),
(5, 2, 15, 5),
(5, 3, 10, 5),
(6, 1, 15, 5),
(6, 2, 4, 5),
(6, 3, 10, 5),
(6, 4, 3, 5),
(6, 5, 24, 5),
(7, 1, 25, 5),
(7, 2, 30, 5),
(7, 3, 40, 5),
(7, 4, 30, 5),
(7, 5, 10, 5),
(8, 1, 40, 5),
(8, 2, 6, 5),
(8, 3, 30, 5),
(8, 4, 4, 5),
(8, 5, 20, 5),
(9, 1, 40, 5),
(9, 2, 9, 5),
(9, 3, 25, 5),
(10, 1, 25, 5),
(10, 2, 20, 5),
(10, 3, 30, 5),
(10, 4, 30, 5),
(10, 5, 30, 5),
(11, 1, 10, 5),
(11, 2, 20, 5),
(11, 3, 20, 5),
(11, 4, 10, 5),
(11, 5, 10, 5),
(12, 1, 30, 2),
(12, 2, 10, 2),
(12, 3, 10, 2),
(13, 1, 30, 5),
(13, 2, 25, 5),
(13, 3, 30, 5),
(13, 4, 10, 5),
(13, 5, 25, 5),
(14, 1, 40, 5),
(14, 2, 30, 5),
(14, 3, 25, 5),
(15, 1, 30, 5),
(15, 2, 25, 5),
(15, 3, 30, 5),
(15, 4, 10, 5),
(15, 5, 15, 5);
GO

-- workshops
INSERT INTO Workshops (BranchID, WorkshopName, BayCapacity, Phone) VALUES
(1, 'Gulberg Service Centre', 8, '042-35761299'),
(2, 'Blue Area Service Centre', 6, '051-2876599'),
(3, 'Karachi Main Service Centre', 10, '021-34567899'),
(4, 'Saddar Service Centre', 4, '051-5123499'),
(5, 'Canal Road Service Centre', 4, '041-8765499');
GO

-- service jobs
INSERT INTO Service_Jobs (WorkshopID, CustomerID, VehicleID, VehicleRegNo, JobDescription, JobPriority, JobStatus, ServiceCharge, CreatedAt, DueDate, CompletedAt) VALUES
(1, 1, 5, NULL, 'Warranty check: rattling sound from dashboard', 'Warranty', 'Completed', 0, '2026-10-01 13:00', '2026-10-06', '2026-10-02 16:00'),
(2, 2, 17, NULL, 'Warranty check: rattling sound from dashboard', 'Warranty', 'Completed', 0, '2026-10-06 10:00', '2026-10-11', '2026-10-09 13:00'),
(3, 3, 20, NULL, 'Periodic maintenance and oil change', 'Urgent', 'Completed', 15500, '2026-10-07 14:00', '2026-10-09', '2026-10-09 17:00'),
(4, 4, 28, NULL, 'AC not cooling, check and service', 'Urgent', 'Completed', 8500, '2026-10-10 14:00', '2026-10-12', '2026-10-13 17:00'),
(3, 13, NULL, 'FDA-20-7781', '1000 km first free service', 'Normal', 'Completed', 8500, '2026-10-13 14:00', '2026-10-18', '2026-10-15 17:00'),
(5, 20, NULL, 'LEB-22-9090', '1000 km first free service', 'Normal', 'Completed', 15500, '2026-10-16 16:00', '2026-10-21', '2026-10-19 19:00'),
(4, 19, NULL, 'ICT-23-1188', '1000 km first free service', 'Urgent', 'In Progress', 15500, '2026-10-20 16:00', '2026-10-22', NULL),
(2, 7, NULL, 'KHI-21-6655', 'AC not cooling, check and service', 'Urgent', 'In Progress', 8500, '2026-10-23 09:00', '2026-10-25', NULL),
(5, 10, NULL, 'LEA-21-4532', 'AC not cooling, check and service', 'Normal', 'In Progress', 22000, '2026-10-25 14:00', '2026-10-30', NULL),
(1, 1, NULL, 'ICT-22-8812', '1000 km first free service', 'Urgent', 'Assigned', 22000, '2026-10-29 11:00', '2026-10-31', NULL),
(2, 12, NULL, 'BKR-19-3321', 'Periodic maintenance and oil change', 'Urgent', 'Assigned', 15500, '2026-10-31 10:00', '2026-11-02', NULL),
(NULL, 13, NULL, 'RIL-23-1044', 'AC not cooling, check and service', 'Normal', 'Pending', 6500, '2026-11-03 10:00', '2026-11-08', NULL),
(NULL, 8, NULL, 'FDA-20-7781', 'Periodic maintenance and oil change', 'Normal', 'Pending', 22000, '2026-11-06 09:00', '2026-11-11', NULL),
(4, 9, NULL, 'LEB-22-9090', 'Periodic maintenance and oil change', 'Normal', 'Cancelled', 0, '2026-11-10 10:00', '2026-11-15', NULL);
GO

-- stock movements of parts
INSERT INTO Inventory_Transactions (StockID, ServiceJobID, TransactionType, Quantity, TransactionDate, Remarks) VALUES
(1, NULL, 'Procurement', 40, '2026-08-21 00:00', 'Opening stock from supplier'),
(6, NULL, 'Procurement', 30, '2026-08-21 00:00', 'Opening stock from supplier'),
(11, NULL, 'Procurement', 20, '2026-08-21 00:00', 'Opening stock from supplier'),
(16, NULL, 'Procurement', 25, '2026-08-21 00:00', 'Opening stock from supplier'),
(21, NULL, 'Procurement', 25, '2026-08-21 00:00', 'Opening stock from supplier'),
(24, NULL, 'Procurement', 15, '2026-08-21 00:00', 'Opening stock from supplier'),
(29, NULL, 'Procurement', 25, '2026-08-21 00:00', 'Opening stock from supplier'),
(34, NULL, 'Procurement', 40, '2026-08-21 00:00', 'Opening stock from supplier'),
(39, NULL, 'Procurement', 40, '2026-08-21 00:00', 'Opening stock from supplier'),
(42, NULL, 'Procurement', 25, '2026-08-21 00:00', 'Opening stock from supplier'),
(47, NULL, 'Procurement', 10, '2026-08-21 00:00', 'Opening stock from supplier'),
(52, NULL, 'Procurement', 30, '2026-08-21 00:00', 'Opening stock from supplier'),
(55, NULL, 'Procurement', 30, '2026-08-21 00:00', 'Opening stock from supplier'),
(60, NULL, 'Procurement', 40, '2026-08-21 00:00', 'Opening stock from supplier'),
(63, NULL, 'Procurement', 30, '2026-08-21 00:00', 'Opening stock from supplier'),
(2, NULL, 'Procurement', 6, '2026-08-22 00:00', 'Opening stock from supplier'),
(7, NULL, 'Procurement', 15, '2026-08-22 00:00', 'Opening stock from supplier'),
(12, NULL, 'Procurement', 40, '2026-08-22 00:00', 'Opening stock from supplier'),
(17, NULL, 'Procurement', 30, '2026-08-22 00:00', 'Opening stock from supplier'),
(22, NULL, 'Procurement', 15, '2026-08-22 00:00', 'Opening stock from supplier'),
(25, NULL, 'Procurement', 4, '2026-08-22 00:00', 'Opening stock from supplier'),
(30, NULL, 'Procurement', 30, '2026-08-22 00:00', 'Opening stock from supplier'),
(35, NULL, 'Procurement', 6, '2026-08-22 00:00', 'Opening stock from supplier'),
(40, NULL, 'Procurement', 10, '2026-08-22 00:00', 'Opening stock from supplier'),
(43, NULL, 'Procurement', 20, '2026-08-22 00:00', 'Opening stock from supplier'),
(48, NULL, 'Procurement', 20, '2026-08-22 00:00', 'Opening stock from supplier'),
(53, NULL, 'Procurement', 10, '2026-08-22 00:00', 'Opening stock from supplier'),
(56, NULL, 'Procurement', 25, '2026-08-22 00:00', 'Opening stock from supplier'),
(61, NULL, 'Procurement', 30, '2026-08-22 00:00', 'Opening stock from supplier'),
(64, NULL, 'Procurement', 25, '2026-08-22 00:00', 'Opening stock from supplier'),
(3, NULL, 'Procurement', 15, '2026-08-23 00:00', 'Opening stock from supplier'),
(8, NULL, 'Procurement', 40, '2026-08-23 00:00', 'Opening stock from supplier'),
(13, NULL, 'Procurement', 20, '2026-08-23 00:00', 'Opening stock from supplier'),
(18, NULL, 'Procurement', 25, '2026-08-23 00:00', 'Opening stock from supplier'),
(23, NULL, 'Procurement', 10, '2026-08-23 00:00', 'Opening stock from supplier'),
(26, NULL, 'Procurement', 15, '2026-08-23 00:00', 'Opening stock from supplier'),
(31, NULL, 'Procurement', 40, '2026-08-23 00:00', 'Opening stock from supplier'),
(36, NULL, 'Procurement', 30, '2026-08-23 00:00', 'Opening stock from supplier'),
(41, NULL, 'Procurement', 25, '2026-08-23 00:00', 'Opening stock from supplier'),
(44, NULL, 'Procurement', 30, '2026-08-23 00:00', 'Opening stock from supplier'),
(49, NULL, 'Procurement', 20, '2026-08-23 00:00', 'Opening stock from supplier'),
(54, NULL, 'Procurement', 10, '2026-08-23 00:00', 'Opening stock from supplier'),
(57, NULL, 'Procurement', 30, '2026-08-23 00:00', 'Opening stock from supplier'),
(62, NULL, 'Procurement', 25, '2026-08-23 00:00', 'Opening stock from supplier'),
(65, NULL, 'Procurement', 30, '2026-08-23 00:00', 'Opening stock from supplier'),
(4, NULL, 'Procurement', 4, '2026-08-24 00:00', 'Opening stock from supplier'),
(9, NULL, 'Procurement', 40, '2026-08-24 00:00', 'Opening stock from supplier'),
(14, NULL, 'Procurement', 25, '2026-08-24 00:00', 'Opening stock from supplier'),
(19, NULL, 'Procurement', 20, '2026-08-24 00:00', 'Opening stock from supplier'),
(27, NULL, 'Procurement', 4, '2026-08-24 00:00', 'Opening stock from supplier'),
(32, NULL, 'Procurement', 30, '2026-08-24 00:00', 'Opening stock from supplier'),
(37, NULL, 'Procurement', 4, '2026-08-24 00:00', 'Opening stock from supplier'),
(45, NULL, 'Procurement', 30, '2026-08-24 00:00', 'Opening stock from supplier'),
(50, NULL, 'Procurement', 10, '2026-08-24 00:00', 'Opening stock from supplier'),
(58, NULL, 'Procurement', 10, '2026-08-24 00:00', 'Opening stock from supplier'),
(66, NULL, 'Procurement', 10, '2026-08-24 00:00', 'Opening stock from supplier'),
(5, NULL, 'Procurement', 10, '2026-08-25 00:00', 'Opening stock from supplier'),
(10, NULL, 'Procurement', 20, '2026-08-25 00:00', 'Opening stock from supplier'),
(15, NULL, 'Procurement', 10, '2026-08-25 00:00', 'Opening stock from supplier'),
(20, NULL, 'Procurement', 20, '2026-08-25 00:00', 'Opening stock from supplier'),
(28, NULL, 'Procurement', 25, '2026-08-25 00:00', 'Opening stock from supplier'),
(33, NULL, 'Procurement', 10, '2026-08-25 00:00', 'Opening stock from supplier'),
(38, NULL, 'Procurement', 20, '2026-08-25 00:00', 'Opening stock from supplier'),
(46, NULL, 'Procurement', 30, '2026-08-25 00:00', 'Opening stock from supplier'),
(51, NULL, 'Procurement', 10, '2026-08-25 00:00', 'Opening stock from supplier'),
(59, NULL, 'Procurement', 25, '2026-08-25 00:00', 'Opening stock from supplier'),
(67, NULL, 'Procurement', 15, '2026-08-25 00:00', 'Opening stock from supplier'),
(3, 3, 'Issue', 1, '2026-10-07 16:00', 'Issued for job 3'),
(26, 3, 'Issue', 4, '2026-10-07 16:00', 'Issued for job 3'),
(3, 5, 'Issue', 1, '2026-10-13 16:00', 'Issued for job 5'),
(26, 5, 'Issue', 1, '2026-10-13 16:00', 'Issued for job 5'),
(5, 6, 'Issue', 1, '2026-10-16 18:00', 'Issued for job 6'),
(28, 6, 'Issue', 1, '2026-10-16 18:00', 'Issued for job 6'),
(4, 7, 'Issue', 1, '2026-10-20 18:00', 'Issued for job 7'),
(27, 7, 'Issue', 1, '2026-10-20 18:00', 'Issued for job 7'),
(40, 8, 'Issue', 1, '2026-10-23 11:00', 'Issued for job 8');
GO

-- approval requests
INSERT INTO Approval_Requests (RequestType, RequestedBy, BookingID, VehicleID, ToBranchID, StockID, Quantity, Amount, Reason, RequestStatus, RequestDate) VALUES
('Discount', 8, 9, NULL, NULL, NULL, NULL, 150000, 'Customer is a repeat buyer, asked for extra discount', 'Approved', '2026-09-28 08:30'),
('Discount', 9, 10, NULL, NULL, NULL, NULL, 300000, 'Customer wants a bigger discount to close the deal', 'Rejected', '2026-09-27 11:45'),
('Vehicle Transfer', 12, NULL, 15, 2, NULL, NULL, NULL, 'Islamabad branch has a customer waiting for this model', 'Approved', '2026-10-08 10:00'),
('Vehicle Transfer', 12, NULL, 1, 3, NULL, NULL, NULL, 'Karachi needs more stock of this model', 'Pending', '2026-11-20 12:00'),
('Refund', 9, 13, NULL, NULL, NULL, NULL, 450000, 'Booking cancelled by customer, advance to be refunded', 'Approved', '2026-11-14 13:00'),
('Procurement', 13, NULL, NULL, NULL, 35, 20, NULL, 'Battery stock is below reorder level', 'Pending', '2026-11-21 15:00'),
('Procurement', 12, NULL, NULL, NULL, NULL, NULL, 4500000, 'Order new Corolla Altis units for Lahore', 'Approved', '2026-10-02 11:00'),
('Discount', 2, 11, NULL, NULL, NULL, NULL, 120000, 'Customer paying full amount upfront', 'Pending', '2026-11-22 16:00');
GO

-- actions taken on the approval requests
INSERT INTO Approval_History (RequestID, ActionBy, Action, Remarks, ActionDate) VALUES
(1, 8, 'Submitted', NULL, '2026-09-28 08:30'),
(1, 1, 'Approved', 'Approved as a loyal customer', '2026-09-28 11:30'),
(2, 9, 'Submitted', NULL, '2026-09-27 11:45'),
(2, 1, 'Rejected', 'Discount too high for this model', '2026-09-27 14:45'),
(3, 12, 'Submitted', NULL, '2026-10-08 10:00'),
(3, 1, 'Approved', 'Transfer approved', '2026-10-08 13:00'),
(4, 12, 'Submitted', NULL, '2026-11-20 12:00'),
(5, 9, 'Submitted', NULL, '2026-11-14 13:00'),
(5, 14, 'Approved', 'Refund approved as per policy', '2026-11-14 16:00'),
(6, 13, 'Submitted', NULL, '2026-11-21 15:00'),
(7, 12, 'Submitted', NULL, '2026-10-02 11:00'),
(7, 14, 'Approved', 'Within budget', '2026-10-02 14:00'),
(8, 2, 'Submitted', NULL, '2026-11-22 16:00');
GO

-- check: number of rows in every table
SELECT 'Roles' AS TableName, COUNT(*) AS TotalRows FROM Roles
UNION ALL SELECT 'Branches', COUNT(*) FROM Branches
UNION ALL SELECT 'Users', COUNT(*) FROM Users
UNION ALL SELECT 'Sales_Consultants', COUNT(*) FROM Sales_Consultants
UNION ALL SELECT 'Customers', COUNT(*) FROM Customers
UNION ALL SELECT 'Car_Models', COUNT(*) FROM Car_Models
UNION ALL SELECT 'Vehicles', COUNT(*) FROM Vehicles
UNION ALL SELECT 'Inquiries', COUNT(*) FROM Inquiries
UNION ALL SELECT 'Consultant_Activities', COUNT(*) FROM Consultant_Activities
UNION ALL SELECT 'Test_Drives', COUNT(*) FROM Test_Drives
UNION ALL SELECT 'Bookings', COUNT(*) FROM Bookings
UNION ALL SELECT 'Payments', COUNT(*) FROM Payments
UNION ALL SELECT 'Invoices', COUNT(*) FROM Invoices
UNION ALL SELECT 'Expenses', COUNT(*) FROM Expenses
UNION ALL SELECT 'Parts', COUNT(*) FROM Parts
UNION ALL SELECT 'Accessories', COUNT(*) FROM Accessories
UNION ALL SELECT 'Part_Stock', COUNT(*) FROM Part_Stock
UNION ALL SELECT 'Workshops', COUNT(*) FROM Workshops
UNION ALL SELECT 'Service_Jobs', COUNT(*) FROM Service_Jobs
UNION ALL SELECT 'Inventory_Transactions', COUNT(*) FROM Inventory_Transactions
UNION ALL SELECT 'Approval_Requests', COUNT(*) FROM Approval_Requests
UNION ALL SELECT 'Approval_History', COUNT(*) FROM Approval_History
UNION ALL SELECT 'Audit_Logs', COUNT(*) FROM Audit_Logs;
GO
