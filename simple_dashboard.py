import streamlit as st
import pandas as pd

# Configuración de la página
st.set_page_config(page_title="Panel de Programación de Enfermeras", layout="wide")

st.title("🏥 Panel de Programación de Enfermeras")
st.markdown("### Versión Simplificada - Enfocada en Métricas Clave")

def cargar_datos():
    """Cargar archivos CSV"""
    try:
        asignaciones_enfermeras = pd.read_csv('nurse_schedule_assignments.csv')
        cobertura_turnos = pd.read_csv('shift_coverage_summary.csv')
        resumen_diario = pd.read_csv('daily_summary.csv')
        return asignaciones_enfermeras, cobertura_turnos, resumen_diario
    except FileNotFoundError as e:
        st.error(f"Error cargando archivos: {e}")
        st.info("Por favor asegúrate de que todos los archivos CSV estén en el mismo directorio que esta aplicación.")
        return None, None, None

# Cargar datos
asignaciones_enfermeras, cobertura_turnos, resumen_diario = cargar_datos()

if asignaciones_enfermeras is not None:
    # Crear pestañas
    tab1, tab2, tab3 = st.tabs(["👥 Asignación de Enfermeras", "📊 Cobertura de Turnos", "📈 Resumen Diario"])
    
    # ============================
    # TAB 1 - ASIGNACIÓN
    # ============================
    with tab1:
        st.header("Asignaciones de Enfermeras y Análisis de Carga Laboral")
        
        # Métricas principales
        col1, col2, col3, col4 = st.columns(4)
        with col1:
            st.metric("Total de Enfermeras", len(asignaciones_enfermeras))
        with col2:
            prom_turnos = asignaciones_enfermeras['TotalShifts'].mean()
            st.metric("Prom. Turnos/Enfermera", f"{prom_turnos:.1f}")
        with col3:
            prom_horas = asignaciones_enfermeras['TotalHours'].mean()
            st.metric("Prom. Horas/Enfermera", f"{prom_horas:.1f}")
        with col4:
            prom_util = asignaciones_enfermeras['UtilizationPercent'].mean()
            st.metric("Prom. Utilización", f"{prom_util:.1f}%")
        
        # Selección de enfermera
        st.subheader("Vista Individual de Enfermera")
        enfermera_sel = st.selectbox("Selecciona Enfermera:", asignaciones_enfermeras['NurseID'].tolist())
        
        datos_enfermera = asignaciones_enfermeras[asignaciones_enfermeras['NurseID'] == enfermera_sel].iloc[0]
        
        col1, col2, col3 = st.columns(3)
        with col1:
            st.metric("Total de Turnos", int(datos_enfermera['TotalShifts']))
        with col2:
            st.metric("Total de Horas", int(datos_enfermera['TotalHours']))
        with col3:
            st.metric("Utilización", f"{datos_enfermera['UtilizationPercent']:.1f}%")
        
        # Turnos asignados
        st.subheader("Turnos Asignados")
        columnas_turno = [col for col in asignaciones_enfermeras.columns if 'Day' in col]
        turnos_asignados = []
        for col in columnas_turno:
            if datos_enfermera[col] > 0.5:
                turnos_asignados.append(col)
        
        if turnos_asignados:
            for turno in turnos_asignados:
                st.write(f"✅ {turno}")
        else:
            st.write("No tiene turnos asignados")
        
        # Tabla completa
        st.subheader("Datos Completos de Enfermeras")
        st.dataframe(asignaciones_enfermeras, use_container_width=True)
    
    # ============================
    # TAB 2 - COBERTURA
    # ============================
    with tab2:
        st.header("Análisis de Cobertura de Turnos")
        
        # Métricas
        col1, col2, col3 = st.columns(3)
        with col1:
            total_turnos = len(cobertura_turnos)
            st.metric("Total de Turnos", total_turnos)
        with col2:
            turnos_ok = len(cobertura_turnos[cobertura_turnos['Status'] == 'OK'])
            st.metric("Turnos Correctamente Cubiertos", f"{turnos_ok}/{total_turnos}")
        with col3:
            turnos_problema = len(cobertura_turnos[cobertura_turnos['Status'] != 'OK'])
            st.metric("Turnos con Problemas", turnos_problema)
        
        # Cobertura por horario
        st.subheader("Cobertura por Franja Horaria")
        
        cobertura_horarios = cobertura_turnos.groupby('TimeSlot').agg({
            'MinRequired': 'mean',
            'MaxAllowed': 'mean', 
            'Actual': 'mean',
            'CoveragePercent': 'mean'
        }).round(1).reset_index()
        
        st.dataframe(cobertura_horarios, use_container_width=True)
        
        # Cobertura diaria
        st.subheader("Patrones de Cobertura Diaria")
        cobertura_dia = cobertura_turnos.groupby('Day').agg({
            'Actual': 'mean',
            'CoveragePercent': 'mean'
        }).round(1).reset_index()
        
        col1, col2 = st.columns(2)
        with col1:
            st.metric("Día con Mayor Cobertura Promedio", f"Día {cobertura_dia.loc[cobertura_dia['CoveragePercent'].idxmax(), 'Day']}")
            st.metric("Día con Menor Cobertura Promedio", f"Día {cobertura_dia.loc[cobertura_dia['CoveragePercent'].idxmin(), 'Day']}")
        
        with col2:
            st.metric("Día con Mayor Personal", f"Día {cobertura_dia.loc[cobertura_dia['Actual'].idxmax(), 'Day']}")
            st.metric("Día con Menor Personal", f"Día {cobertura_dia.loc[cobertura_dia['Actual'].idxmin(), 'Day']}")
        
        # Tabla completa turnos
        st.subheader("Datos Completos de Turnos")
        st.dataframe(cobertura_turnos, use_container_width=True)
    
    # ============================
    # TAB 3 - RESUMEN DIARIO
    # ============================
    with tab3:
        st.header("Resumen de Desempeño Diario")
        
        col1, col2, col3 = st.columns(3)
        with col1:
            prom_horas_diarias = resumen_diario['TotalHours'].mean()
            st.metric("Prom. Horas Diarias", f"{prom_horas_diarias:.0f}")
        with col2:
            prom_util_diaria = resumen_diario['UtilizationPercent'].mean()
            st.metric("Prom. Utilización Diaria", f"{prom_util_diaria:.1f}%")
        with col3:
            mejor_dia = resumen_diario.loc[resumen_diario['UtilizationPercent'].idxmax(), 'Day']
            st.metric("Día Más Eficiente", f"Día {mejor_dia}")
        
        st.subheader("Tendencias de Desempeño Diario")
        
        col1, col2 = st.columns(2)
        with col1:
            st.line_chart(resumen_diario.set_index('Day')['TotalHours'])
            st.caption("Horas Totales por Día")
        
        with col2:
            st.line_chart(resumen_diario.set_index('Day')['UtilizationPercent'])
            st.caption("Porcentaje de Utilización por Día")
        
        st.subheader("Eficiencia Diaria del Personal")
        
        col1, col2, col3 = st.columns(3)
        with col1:
            total_horas_semana = resumen_diario['TotalHours'].sum()
            st.metric("Total Horas Semanales", f"{total_horas_semana:.0f}")
        with col2:
            horas_max = len(asignaciones_enfermeras) * 40
            util_sem = (total_horas_semana / horas_max) * 100
            st.metric("Utilización Semanal", f"{util_sem:.1f}%")
        with col3:
            prom_enfermeras_dia = resumen_diario['AvgNursesPerShift'].mean() * 3
            st.metric("Prom. Enfermeras por Día", f"{prom_enfermeras_dia:.1f}")
        
        st.subheader("Datos Completos del Resumen Diario")
        st.dataframe(resumen_diario, use_container_width=True)

else:
    st.error("¡No se encontraron los archivos de datos!")
    st.markdown("""
    ## Archivos Requeridos:
    Asegúrate de incluir los siguientes archivos en el mismo directorio:
    - `nurse_schedule_assignments.csv`
    - `shift_coverage_summary.csv`
    - `daily_summary.csv`
    
    ## Instalación:
    Si Streamlit no está instalado, ejecuta:
    ```bash
    python -m pip install streamlit
    ```
    
    Luego ejecuta la aplicación con:
    ```bash
    python -m streamlit run simple_dashboard.py
    ```
    """)
