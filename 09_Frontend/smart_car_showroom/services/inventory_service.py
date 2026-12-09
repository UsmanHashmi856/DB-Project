"""Vehicles, car models, parts and part stock."""
from services.auth_service import require_role
from services.database_service import insert_and_get_id, execute, fetch_df, fetch_one, transaction

ADMIN, INVENTORY = "Administrator", "Inventory Manager"
CONDITIONS = ["New", "Used", "Trade-In"]
VEHICLE_STATUSES = ["Available", "Reserved", "Sold", "Delivered"]
BODY_TYPES = ["Sedan", "Hatchback", "SUV", "Crossover", "Pickup", "Van"]
FUEL_TYPES = ["Petrol", "Diesel", "Hybrid", "Electric"]
ACCESSORY_TYPES = ["Floor Mats", "Alloy Rims", "Dash Cam", "Seat Covers", "Other"]


def branches(user):
    return fetch_df(user, "SELECT BranchID, BranchName, City FROM Branches WHERE IsActive = 1 ORDER BY BranchID")


def car_models(user):
    return fetch_df(user, """SELECT CarModelID, Make, ModelName, Variant, BodyType, FuelType, EngineCC,
                                    Make + ' ' + ModelName + ' ' + Variant AS ModelLabel
                             FROM Car_Models ORDER BY Make, ModelName, Variant""")


# Vehicles (full details, Admin / Inventory only)
def search_vehicles(user, branch_id=None, car_model_id=None, status=None, text=""):
    require_role(user, ADMIN, INVENTORY)
    sql = """SELECT v.VehicleID, v.VIN, cm.Make, cm.ModelName, cm.Variant, v.Colour, v.ManufactureYear,
                    v.Mileage, v.VehicleCondition, v.VehicleStatus, b.BranchName, v.PurchaseCost,
                    v.SellingPrice, v.TradeInValue, v.StockInDate, v.BranchID, v.CarModelID
             FROM Vehicles v
             JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
             JOIN Branches b ON b.BranchID = v.BranchID
             WHERE (v.VIN LIKE ? OR cm.Make LIKE ? OR cm.ModelName LIKE ?)"""
    like = f"%{text.strip()}%"
    params = [like, like, like]
    for column, value in (("v.BranchID", branch_id), ("v.CarModelID", car_model_id), ("v.VehicleStatus", status)):
        if value:
            sql += f" AND {column} = ?"   # column names are fixed in the code, only values are parameters
            params.append(value)
    return fetch_df(user, sql + " ORDER BY v.VehicleID DESC", params)


def add_vehicle(user, car_model_id, branch_id, vin, colour, year, mileage, cost, price, condition, trade_in_value):
    require_role(user, ADMIN, INVENTORY)
    vin = vin.strip().upper()
    if len(vin) != 17:
        raise ValueError("The VIN must have exactly 17 characters.")
    if price <= 0 or cost <= 0:
        raise ValueError("Purchase cost and selling price must be more than 0.")
    new_id = insert_and_get_id(user, """
        INSERT INTO Vehicles (CarModelID, BranchID, VIN, Colour, ManufactureYear, Mileage, PurchaseCost,
                              SellingPrice, VehicleCondition, TradeInValue)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (car_model_id, branch_id, vin, colour.strip(), year, mileage, cost, price, condition,
         trade_in_value if condition == "Trade-In" else None))
    return new_id


def update_vehicle(user, vehicle_id, colour, mileage, price, condition):
    """Status and branch are not edited here: status is changed by bookings / payments /
    delivery (triggers) and branch by an approved transfer request."""
    require_role(user, ADMIN, INVENTORY)
    count = execute(user, """
        UPDATE Vehicles SET Colour = ?, Mileage = ?, SellingPrice = ?, VehicleCondition = ?
        WHERE VehicleID = ? AND VehicleStatus = 'Available'""", (colour.strip(), mileage, price, condition, vehicle_id))
    if count == 0:
        raise ValueError("Only an available car can be edited (reserved and sold cars are locked).")


def add_car_model(user, make, model, variant, body_type, fuel_type, engine_cc):
    require_role(user, ADMIN, INVENTORY)
    execute(user, """INSERT INTO Car_Models (Make, ModelName, Variant, BodyType, FuelType, EngineCC)
                     VALUES (?, ?, ?, ?, ?, ?)""", (make.strip(), model.strip(), variant.strip(), body_type, fuel_type, engine_cc))


# Parts
def part_stock(user, branch_id=None):
    sql = """SELECT ps.StockID, p.PartNumber, p.PartName, p.Category, b.BranchName, ps.Quantity,
                    ps.ReorderLevel, p.UnitPrice, ps.Quantity * p.UnitPrice AS StockValue,
                    CASE WHEN ps.Quantity <= ps.ReorderLevel THEN 'Low' ELSE 'OK' END AS StockLevel,
                    ps.BranchID, p.PartID
             FROM Part_Stock ps
             JOIN Parts p ON p.PartID = ps.PartID
             JOIN Branches b ON b.BranchID = ps.BranchID"""
    params = []
    if branch_id:
        sql += " WHERE ps.BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " ORDER BY b.BranchName, p.PartName", params)


def low_stock(user, branch_id=None):
    """Low_Stock_Parts_View (WITH CHECK OPTION) is the source of the stock alerts."""
    sql = """SELECT l.StockID, p.PartNumber, p.PartName, l.BranchID, l.Quantity, l.ReorderLevel
             FROM Low_Stock_Parts_View l JOIN Parts p ON p.PartID = l.PartID"""
    params = []
    if branch_id:
        sql += " WHERE l.BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " ORDER BY l.Quantity", params)


def parts(user):
    return fetch_df(user, "SELECT PartID, PartNumber, PartName, Category, UnitPrice FROM Parts ORDER BY PartName")


def register_part(user, part_number, part_name, category, unit_price, accessory_type, warranty_months,
                  branch_id, opening_qty, reorder_level):
    """Part + accessory details + first stock row, in one transaction."""
    require_role(user, ADMIN, INVENTORY)
    if unit_price <= 0:
        raise ValueError("Unit price must be more than 0.")
    with transaction(user) as cur:
        cur.execute("""INSERT INTO Parts (PartNumber, PartName, Category, UnitPrice) VALUES (?, ?, ?, ?);
                       SELECT CAST(SCOPE_IDENTITY() AS INT);""",
                    part_number.strip().upper(), part_name.strip(), category, unit_price)
        cur.nextset()
        part_id = cur.fetchone()[0]
        if category == "Accessory":
            cur.execute("INSERT INTO Accessories (PartID, AccessoryType, WarrantyMonths) VALUES (?, ?, ?)",
                        part_id, accessory_type, warranty_months)
        cur.execute("INSERT INTO Part_Stock (PartID, BranchID, Quantity, ReorderLevel) VALUES (?, ?, ?, ?)",
                    part_id, branch_id, opening_qty, reorder_level)
    return part_id


def add_stock_row(user, part_id, branch_id, reorder_level):
    require_role(user, ADMIN, INVENTORY)
    execute(user, "INSERT INTO Part_Stock (PartID, BranchID, Quantity, ReorderLevel) VALUES (?, ?, 0, ?)",
            (part_id, branch_id, reorder_level))


def record_stock_movement(user, stock_id, transaction_type, quantity, remarks):
    """Return (+) or Adjustment (-). The trigger changes Part_Stock and refuses negative stock.
    New stock (procurement) comes only through an approved procurement request."""
    require_role(user, ADMIN, INVENTORY)
    if transaction_type not in ("Return", "Adjustment"):
        raise ValueError("Use a procurement request for new stock.")
    if quantity <= 0:
        raise ValueError("Quantity must be more than 0.")
    execute(user, """INSERT INTO Inventory_Transactions (StockID, TransactionType, Quantity, Remarks)
                     VALUES (?, ?, ?, ?)""", (stock_id, transaction_type, quantity, remarks or None))


def stock_movements(user, branch_id=None, limit=200):
    sql = """SELECT TOP (?) t.TransactionID, t.TransactionDate, p.PartName, ps.BranchID, t.TransactionType,
                    t.Quantity, t.ServiceJobID, t.Remarks
             FROM Inventory_Transactions t
             JOIN Part_Stock ps ON ps.StockID = t.StockID
             JOIN Parts p ON p.PartID = ps.PartID"""
    params = [limit]
    if branch_id:
        sql += " WHERE ps.BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " ORDER BY t.TransactionID DESC", params)
