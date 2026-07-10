PROYECTO RESTAURANTE - SQL SERVER + PYTHON + HTML
=================================================

Base de datos: RestauranteAvance1
Motor: Microsoft SQL Server
Aplicacion: Flask

ARCHIVOS
--------
1. restaurante.sql
   Crea y actualiza la base de datos del restaurante. Incluye:
   - Tablas Cliente, Plato, Pedido, HistorialMovimiento y AuditoriaPedido.
   - Claves primarias, claves foraneas, restricciones CHECK y valores DEFAULT.
   - Datos iniciales.
   - Transaccion de tres platos: se graba todo o no se graba nada.
   - Vista de pedidos y vista de inventario.
   - Funcion escalar para contar pedidos por cliente.
   - Funcion escalar para contar movimientos por nombre de plato.
   - Funcion tabla para consultar un plato por ID.
   - Trigger AFTER INSERT para registrar salidas por pedido.
   - Trigger AFTER INSERT para actualizar stock desde el historial.
   - Trigger AFTER UPDATE con mensaje de tabla actualizada.
   - Procedimientos almacenados para clientes, platos, pedidos e ingresos de stock.

2. app.py
   Conecta Python con SQL Server y ejecuta la aplicacion web.
   Usa pyodbc si esta instalado; si no, usa mssql-python.

3. templates/index.html
   Interfaz web para registrar clientes, platos, pedidos, reponer stock
   y revisar el historial de inventario.

4. requirements.txt
   Librerias necesarias para esta computadora:
   Flask y mssql-python.

EJECUCION RECOMENDADA CON DOCKER
--------------------------------
1. Abre Docker Desktop.

2. Abre una terminal en esta carpeta:

       C:\Users\TEO\Desktop\Universidad\26-1\Base_de_datos\Proyecto\proyecto_restaurante

3. Levanta todo el proyecto:

       docker compose up -d --build

4. Abre la aplicacion:

       http://127.0.0.1:5000

5. Para detener los contenedores:

       docker compose down

CONEXION A SQL SERVER MANAGEMENT STUDIO
---------------------------------------
Servidor:

       localhost,1433

Autenticacion:

       SQL Server Authentication

Usuario:

       sa

Contrasena:

       Restaurante_2026!

Base de datos:

       RestauranteAvance1

Si quieres entrar desde otro dispositivo de la misma red, usa la IP de esta PC:

       IP_DE_ESTA_PC,1433

Tambien debes permitir el puerto 1433 en el firewall de Windows.

EJECUCION LOCAL SIN DOCKER
--------------------------
1. Ejecuta el script SQL en SQL Server:

       sqlcmd -S localhost -E -b -i restaurante.sql

2. Instala las librerias:

       python -m pip install -r requirements.txt

3. Ejecuta la aplicacion:

       python app.py

4. Abre en el navegador:

       http://127.0.0.1:5000

NOTAS
-----
- La aplicacion usa autenticacion de Windows.
- Si tu instancia no es localhost, cambia SERVER en app.py.
- El script restaurante.sql se puede ejecutar mas de una vez sin duplicar datos base.
- El historial de inventario sirve como evidencia de auditoria basica, util para el enfoque de ciberseguridad.
