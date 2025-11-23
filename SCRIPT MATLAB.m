clear all
close all
clc

function nurse_scheduling_large_scale()

% Modelo de Programación Matemática para Asignación de Enfermeras a Gran Escala
% Apuntando a ~2000 variables con 96 enfermeras

%% Parámetros del Problema - ESCALADO
TN = 96;        % Número total de enfermeras (incrementado desde 10 para obtener >2000 variables)
WH = 40;        % Máximo de horas trabajadas por semana por enfermera
shift_hours = 8; % Horas por turno
num_days = 7;   % Días por semana
shifts_per_day = 3; % Turnos por día
total_shifts = num_days * shifts_per_day; % 21 turnos por semana

% Calcular total de variables
total_variables = TN * total_shifts;
fprintf('Variables objetivo totales: >2000\n');
fprintf('Variables reales totales: %d\n', total_variables);

% Escalar los mínimos y máximos de enfermeras requeridas por turno
base_N_min = [3, 2, 1, 3, 3, 1, 4, 2, 1, 4, 2, 1, 3, 2, 1, 1, 1, 1, 1, 1, 1];
base_N_max = [5, 3, 2, 4, 4, 2, 5, 3, 2, 5, 3, 2, 4, 4, 2, 2, 1, 1, 1, 1, 1];

% Escalar requisitos proporcionalmente al número de enfermeras
scale_factor = TN / 10; % Original era para 10 enfermeras
N_min = round(base_N_min * scale_factor);
N_max = round(base_N_max * scale_factor * 1.2); % Ligeramente mayor para flexibilidad

% Asegurar que los mínimos sean al menos 1
N_min = max(N_min, 1);

fprintf('Factor de escala: %.1f\n', scale_factor);
fprintf('Rango de N_min: [%d - %d]\n', min(N_min), max(N_min));
fprintf('Rango de N_max: [%d - %d]\n', min(N_max), max(N_max));

%% Crear problema de optimización
prob = optimproblem('Description', 'Problema de Asignación de Enfermeras a Gran Escala');

%% Variables de decisión
fprintf('Creando variables de decisión...\n');
x = optimvar('x', TN, total_shifts, 'Type', 'integer', 'LowerBound', 0, 'UpperBound', 1);

%% Función Objetivo
fprintf('Configurando función objetivo...\n');
total_working_hours = shift_hours * sum(x, 'all');
prob.Objective = (WH * TN) - total_working_hours;

%% Restricciones
fprintf('Agregando restricciones...\n');

% 1. Horas máximas por enfermera
fprintf('Agregando restricciones de horas máximas...\n');
for i = 1:TN
    prob.Constraints.(sprintf('max_hours_nurse_%d', i)) = ...
        shift_hours * sum(x(i,:)) <= WH;
end

% 2. Restricciones de descanso - simplificadas para gran escala
fprintf('Agregando restricciones de descanso...\n');
for i = 1:TN
    for j = 1:total_shifts-2
        prob.Constraints.(sprintf('rest_nurse%d_shift%d', i, j)) = ...
            x(i, j) + x(i, j+1) + x(i, j+2) <= 1;
    end
end

% 3. Restricciones de cobertura por turno
fprintf('Agregando restricciones de cobertura...\n');
for j = 1:total_shifts
    nurses_on_shift = sum(x(:,j));
    prob.Constraints.(sprintf('min_coverage_shift_%d', j)) = ...
        nurses_on_shift >= N_min(j);
    prob.Constraints.(sprintf('max_coverage_shift_%d', j)) = ...
        nurses_on_shift <= N_max(j);
end

% 4. Restricción de máximo un turno por día
fprintf('Agregando restricciones de un turno por día...\n');
for i = 1:TN
    for day = 1:num_days
        day_shifts = (day-1)*shifts_per_day + 1 : day*shifts_per_day;
        prob.Constraints.(sprintf('one_shift_per_day_nurse%d_day%d', i, day)) = ...
            sum(x(i, day_shifts)) <= 1;
    end
end

%% Resolver el problema
fprintf('\n=== RESOLVIENDO PROBLEMA A GRAN ESCALA ===\n');
fprintf('Total de enfermeras: %d\n', TN);
fprintf('Total de turnos: %d\n', total_shifts);
fprintf('Total de variables: %d\n', total_variables);

% Contar restricciones
constraint_fields = fieldnames(prob.Constraints);
num_constraints = 0;
for i = 1:length(constraint_fields)
    current_constraint = prob.Constraints.(constraint_fields{i});
    if isa(current_constraint, 'optimeq') || isa(current_constraint, 'optimiq')
        num_constraints = num_constraints + 1;
    else
        num_constraints = num_constraints + numel(current_constraint);
    end
end

fprintf('Total de restricciones: %d\n', num_constraints);

% Iniciar temporizador
tic;

% Opciones del solver para problemas grandes
options = optimoptions('intlinprog', ...
    'Display', 'final', ...
    'MaxTime', 600, ... % Límite de 10 minutos
    'Heuristics', 'basic', ...
    'CutMaxIterations', 10);

fprintf('Iniciando solver...\n');
[sol, fval, exitflag, output] = solve(prob, 'Options', options);

solution_time = toc;

%% Mostrar resultados
fprintf('\n=== RESULTADOS DE LA SOLUCIÓN ===\n');
fprintf('Exit flag: %d\n', exitflag);
fprintf('Valor de la función objetivo: %.2f\n', fval);
fprintf('Tiempo total inactivo: %.2f horas\n', fval);
fprintf('Total de horas trabajadas: %.2f horas\n', WH*TN - fval);
fprintf('Tiempo de solución: %.2f segundos\n', solution_time);

if exitflag > 0
    display_summary_results(sol.x, TN, total_shifts, shift_hours, WH, N_min, N_max);
    
    % === AGREGADO: Exportar resultados a archivos ===
    export_results_to_files(sol, TN, total_shifts, shift_hours, WH, N_min, N_max, num_days, shifts_per_day);
    
else
    fprintf('No se encontró solución factible dentro del límite de tiempo.\n');
    fprintf('Considere relajar restricciones o aumentar el tiempo del solver.\n');
end

end

function display_summary_results(x, TN, total_shifts, shift_hours, WH, N_min, N_max)
%% Mostrar resultados resumidos para problemas grandes
fprintf('\n=== RESULTADOS RESUMIDOS ===\n');

% Estadísticas de carga laboral por enfermera
shifts_per_nurse = sum(x > 0.5, 2);
hours_per_nurse = shifts_per_nurse * shift_hours;

fprintf('Estadísticas de carga laboral:\n');
fprintf('Promedio de turnos por enfermera: %.2f\n', mean(shifts_per_nurse));
fprintf('Promedio de horas por enfermera: %.2f\n', mean(hours_per_nurse));
fprintf('Turnos mínimos: %d\n', min(shifts_per_nurse));
fprintf('Turnos máximos: %d\n', max(shifts_per_nurse));
fprintf('Desviación estándar: %.2f\n', std(shifts_per_nurse));

% Análisis de cobertura por turno
coverage_violations = 0;
for j = 1:total_shifts
    actual = sum(x(:,j) > 0.5);
    if actual < N_min(j) || actual > N_max(j)
        coverage_violations = coverage_violations + 1;
    end
end

fprintf('\nAnálisis de cobertura por turno:\n');
fprintf('Turnos con violaciones de cobertura: %d/%d (%.1f%%)\n', ...
    coverage_violations, total_shifts, (coverage_violations/total_shifts)*100);

% Utilización general
total_hours_worked = sum(hours_per_nurse);
max_possible_hours = TN * WH;
utilization = (total_hours_worked / max_possible_hours) * 100;

fprintf('\nUtilización general:\n');
fprintf('Total de horas trabajadas: %.0f\n', total_hours_worked);
fprintf('Máximo de horas posibles: %.0f\n', max_possible_hours);
fprintf('Tasa de utilización: %.1f%%\n', utilization);

% Violaciones de horas máximas
hours_violations = sum(hours_per_nurse > WH);
fprintf('Enfermeras que exceden horas máximas: %d/%d (%.1f%%)\n', ...
    hours_violations, TN, (hours_violations/TN)*100);

% Muestra (primeras 5 enfermeras, primeros 10 turnos)
fprintf('\n=== EJEMPLO DE HORARIO (Primeras 5 enfermeras, primeros 10 turnos) ===\n');
fprintf('Nurse\\Shift |');
for j = 1:10
    fprintf(' S%2d ', j);
end
fprintf('\n%s\n', repmat('-', 1, 13 + 10*5));

for i = 1:min(5, TN)
    fprintf('Nurse %3d  |', i);
    for j = 1:10
        if x(i,j) > 0.5
            fprintf('  X  ');
        else
            fprintf('  -  ');
        end
    end
    fprintf('\n');
end

% Mostrar requisitos escalados (primeros 10 turnos)
fprintf('\n=== REQUISITOS ESCALADOS (Primeros 10 turnos) ===\n');
fprintf('Shift | Min Req | Max Req | Actual | Status\n');
fprintf('%s\n', repmat('-', 1, 50));

for j = 1:min(10, total_shifts)
    actual = sum(x(:,j) > 0.5);
    if actual >= N_min(j) && actual <= N_max(j)
        status = 'OK';
    else
        status = 'VIOLATION';
    end
    
    fprintf('S%2d    |    %2d   |    %2d   |   %2d   | %s\n', ...
        j, N_min(j), N_max(j), actual, status);
end
end

function export_results_to_files(sol, TN, total_shifts, shift_hours, WH, N_min, N_max, num_days, shifts_per_day)
%% Exportar resultados a múltiples formatos para uso externo

fprintf('\n=== EXPORTANDO RESULTADOS A ARCHIVOS ===\n');

% Extraer matriz de solución
x = sol.x;

%% 1. Exportar horario de enfermeras a CSV (Excel)
fprintf('Exportando horario de enfermeras a CSV...\n');

% Crear encabezados
headers = {'NurseID'};
for j = 1:total_shifts
    day = ceil(j / shifts_per_day);
    shift_num = mod(j-1, shifts_per_day) + 1;
    headers{end+1} = sprintf('Day%d_Shift%d', day, shift_num);
end
headers{end+1} = 'TotalShifts';
headers{end+1} = 'TotalHours';
headers{end+1} = 'UtilizationPercent';

% Crear matriz de datos
schedule_data = zeros(TN, length(headers));
for i = 1:TN
    schedule_data(i, 1) = i; % ID de enfermera
    schedule_data(i, 2:total_shifts+1) = x(i, :); % Asignaciones
    schedule_data(i, total_shifts+2) = sum(x(i, :) > 0.5); % Total turnos
    schedule_data(i, total_shifts+3) = schedule_data(i, total_shifts+2) * shift_hours; % Total horas
    schedule_data(i, total_shifts+4) = (schedule_data(i, total_shifts+3) / WH) * 100; % %
end

% Guardar CSV
csvwrite_with_headers('nurse_schedule_assignments.csv', schedule_data, headers);
fprintf('✓ Asignaciones guardadas en: nurse_schedule_assignments.csv\n');

%% 2. Exportar resumen de cobertura de turnos
fprintf('Exportando resumen de cobertura de turnos a CSV...\n');

coverage_headers = {'Shift', 'Day', 'ShiftNumber', 'TimeSlot', 'MinRequired', 'MaxAllowed', 'Actual', 'Status', 'CoveragePercent'};
shift_times = {'08:00-16:00', '16:00-00:00', '00:00-08:00'};

% Crear archivo CSV
fid = fopen('shift_coverage_summary.csv', 'w');
fprintf(fid, 'Shift,Day,ShiftNumber,TimeSlot,MinRequired,MaxAllowed,Actual,Status,CoveragePercent\n');
for j = 1:total_shifts
    actual = sum(x(:,j) > 0.5);
    day = ceil(j / shifts_per_day);
    shift_num = mod(j-1, shifts_per_day) + 1;
    time_slot = shift_times{shift_num};
    
    coverage_pct = (actual / N_max(j)) * 100;
    
    if actual < N_min(j)
        status = 'UNDERSTAFFED';
    elseif actual > N_max(j)
        status = 'OVERSTAFFED';
    else
        status = 'OK';
    end
    
    fprintf(fid, '%d,%d,%d,%s,%d,%d,%d,%s,%.2f\n', ...
        j, day, shift_num, time_slot, N_min(j), N_max(j), actual, status, coverage_pct);
end
fclose(fid);
fprintf('✓ Cobertura guardada en: shift_coverage_summary.csv\n');

%% 3. Exportar resumen diario a CSV
fprintf('Exportando resumen diario a CSV...\n');

daily_headers = {'Day', 'TotalShifts', 'TotalHours', 'AvgNursesPerShift', 'UtilizationPercent'};
daily_data = zeros(num_days, length(daily_headers));

for day = 1:num_days
    day_shifts = (day-1)*shifts_per_day + 1 : day*shifts_per_day;
    daily_shifts = sum(sum(x(:, day_shifts) > 0.5));
    daily_hours = daily_shifts * shift_hours;
    avg_nurses = daily_shifts / shifts_per_day;
    daily_utilization = (daily_hours / (TN * WH / num_days)) * 100;
    
    daily_data(day, :) = [day, daily_shifts, daily_hours, avg_nurses, daily_utilization];
end

csvwrite_with_headers('daily_summary.csv', daily_data, daily_headers);
fprintf('✓ Resumen diario guardado en: daily_summary.csv\n');

%% 4. Exportar parámetros del problema a JSON
fprintf('Exportando parámetros del problema a JSON...\n');

problem_params = struct();
problem_params.TotalNurses = TN;
problem_params.MaxHoursPerNurse = WH;
problem_params.ShiftHours = shift_hours;
problem_params.NumDays = num_days;
problem_params.ShiftsPerDay = shifts_per_day;
problem_params.TotalShifts = total_shifts;
problem_params.MinNursesPerShift = N_min;
problem_params.MaxNursesPerShift = N_max;
problem_params.TotalVariables = TN * total_shifts;

% Convertir a JSON
json_str = jsonencode(problem_params, 'PrettyPrint', true);

% Guardar archivo
fid = fopen('problem_parameters.json', 'w');
fprintf(fid, '%s', json_str);
fclose(fid);
fprintf('✓ Parámetros guardados en: problem_parameters.json\n');

fprintf('\n=== TODOS LOS ARCHIVOS SE EXPORTARON EXITOSAMENTE ===\n');
fprintf('Pueden abrirse en Excel, Python, R u otras herramientas.\n');

end

function csvwrite_with_headers(filename, data, headers)
%% Función auxiliar para escribir archivos CSV con encabezados
fid = fopen(filename, 'w');

% Escribir encabezados
for i = 1:length(headers)
    if i == length(headers)
        fprintf(fid, '%s', headers{i});
    else
        fprintf(fid, '%s,', headers{i});
    end
end
fprintf(fid, '\n');

% Escribir datos
for i = 1:size(data, 1)
    for j = 1:size(data, 2)
        if j == size(data, 2)
            fprintf(fid, '%.6f', data(i,j));
        else
            fprintf(fid, '%.6f,', data(i,j));
        end
    end
    fprintf(fid, '\n');
end
fclose(fid);
end

% Ejecutar el modelo
nurse_scheduling_large_scale();
