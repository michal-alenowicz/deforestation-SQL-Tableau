-- imported def_area_2004_2019.csv as def_area table in DBeaver
-- imported inpe_brazilian_amazon_fires_1999_2019.csv as def_fires table in DBeaver
-- imported el_nino_la_nina_1999_2019.csv as def_ninos table in DBeaver

select * from def_area da 

select * from def_fires df
order by year, month, state;

select * from def_ninos dn
order by "start year" 

--def_fires table is very useful wityh its coordinates
--save it as a view just to remember to export it to .csv 
create or replace view def_fires_with_coordinates as
	select * from def_fires df
	order by year, month, state;

--check view
select * from def_fires_with_coordinates;


--what phenomenon values are there in def_ninos?
select distinct phenomenon from def_ninos;

--what severity values are there in def_ninos?
select distinct severity from def_ninos;

--what were the durations of the phenomenons (in years)?
select *, ("end year" - "start year") as duration from def_ninos dn
	order by "start year";
--each phenomenon had duration = 1, which will make the analysis easier. 



--what states are there in def_fires?
select distinct state from def_fires df;

--how many states are there in def_fires?
select count(distinct state) from def_fires df;


--all fires by year
select year, sum(firespots) from def_fires df
	group by year
	order by year;

--SAVE THE ABOVE QUERY AS A VIEW!
create or replace view def_fires_by_year as
	select year, sum(firespots) from def_fires df
	group by year
	order by year;

--sum of fires by year and state
select year, state, sum(firespots) from def_fires df
	group by year, state
	order by year, state;

--SAVE THE ABOVE QUERY AS A VIEW!
create or replace view def_fires_by_year_state as
	select year, state, sum(firespots) from def_fires df
	group by year, state
	order by year, state;

--the view is working
select * from def_fires_by_year_state dfbys; 


--AVERAGE yearly number of fires by state
select state, round(avg(total_fires),0) as avg_yearly_fires from
	(select year, state, sum(firespots) as total_fires from def_fires df
		group by state, year
		order by state, year) as sub
	group by state;
--OBSERVATION: some states clearly stand out, to be shown in Tableau


--AVERAGE number of fires by month (across all states and available years)
select month, round(avg(firespots),0) from def_fires df 
	group by month
	order by month;
--OBSERVATION: most fires in August-November, to be shown in Tableau


--join the "fires" view and the def_ninos table
--bear in mind that Ninos did not occur in certain years, so NULLS are expected
select * from def_fires_by_year fys
	left join def_ninos dn on fys.year = dn."start year"
	order by year;


--try to express "severity" as a numerical value, to enable searches for correlation
--SAVE THIS AS A VIEW
create or replace view def_fires_vs_ninos_sev as
select year, sum as firespots, phenomenon, severity,
CASE
  WHEN sub.severity = 'Weak' THEN 1
  WHEN sub.severity = 'Moderate' THEN 2
  when sub.severity = 'Strong' then 3
  when sub.severity = 'Very Strong' then 4
ELSE
  0
END AS "severity_numerical" from 
(select * from def_fires_by_year fys
	left join def_ninos dn on fys.year = dn."start year"
	order by year) as sub;

--check if the view is working
select * from def_fires_vs_ninos_sev dfvns;

--use the above view to check for correlations between severity and fires
select corr("firespots", "severity_numerical") from def_fires_vs_ninos_sev; -- corr = 0.14

select corr("firespots", "severity_numerical") from 
	(select * from def_fires_vs_ninos_sev where "phenomenon" != 'El Nino') as sub; -- corr = 0.10

select corr("firespots", "severity_numerical") from 
	(select * from def_fires_vs_ninos_sev where "phenomenon" != 'La Nina') as sub; -- corr = -0.04
-- NO EVIDENT CORRELATION BETWEEN NINOS SEVERITY AND NUMBER OF FIRES

	
--However, check average number of fires per year, grouped by El Nino/La Nina/NULL:
select phenomenon, avg(firespots) as avg_fires_per_year from def_fires_vs_ninos_sev
	group by phenomenon;
-- OBSERVATION: AVG number of fires per year is much greater among years when El Nino (139.42) than when La Nina (111.41) or when no phenomenon (95.52)
--to be shown in Tableau
	

--for def_area, check if summing indiviual states gives the same yearly total as stated in the AMZ LEGAL column
SELECT "Ano/Estados" as year, ("AC"+"AM"+"AP"+"MA"+"MT"+"PA"+"RO"+"RR"+"TO") as states_sum, "AMZ LEGAL"
    FROM def_area da;


--the same check, with added bool column based on value comparison (all turn out to be equal)
WITH row_totals_comparison AS (
	SELECT "Ano/Estados" as year, ("AC"+"AM"+"AP"+"MA"+"MT"+"PA"+"RO"+"RR"+"TO") as states_sum, "AMZ LEGAL" as amz_total
    	FROM def_area da)
    SELECT year, states_sum, amz_total, (states_sum = amz_total) as bool_if_equal from row_totals_comparison;

--the above check shows that "AMZ LEGAL" in each row is in fact a valid total sum of all the states in this row



--UNPIVOT the def_area table to make it more useful!
--at the same time, change the state codes to full state names, as used in other tables
--THIS ONE IS SO USEFUL THAT IT IS ALSO SAVED AS A VIEW HERE
create or replace view def_area_unpivoted as
select "Ano/Estados" as year, t.state, t.area
from def_area da
  cross join lateral (
     values 
       (da."AC", 'ACRE'),
       (da."AM", 'AMAZONAS'),
       (da."AP", 'AMAPA'),
       (da."MA", 'MARANHAO'),
       (da."MT", 'MATO GROSSO'),
       (da."PA", 'PARA'),
       (da."RO", 'RONDONIA'),
       (da."RR", 'RORAIMA'),
       (da."TO", 'TOCANTINS')
  ) as t(area,state)
order by year, state;

--the view is working
select * from def_area_unpivoted;


--now the view with deforested area and the view with fires may be JOINED on year and state
--years 1999-2004 only exist in one view, so they are not useful here. They will be lost in the INNER JOIN, and that's OK.
create or replace view def_area_vs_fires as
select au.year, au.state, area as deforested_area, sum as firespots from def_area_unpivoted au 
	inner join def_fires_by_year_state fys on 
		au.year = fys.year and au.state = fys.state;

--check the view
select * from def_area_vs_fires;


--check correlation between deforested area and fires!
select corr("deforested_area","firespots") from 
	(select au.year, au.state, area as deforested_area, sum as firespots from def_area_unpivoted au 
	inner join def_fires_by_year_state fys on 
		au.year = fys.year and au.state = fys.state) as sub;
-- OBSERVATION: correlation is 0.906 !


--simplified view of deforested_area and firespots by year (regardless of state)
select year, sum(deforested_area) as area, sum(firespots) as firespots from def_area_vs_fires
	group by "year" 
	order by "year";

--join the above simplified view with data on Ninos in 2004-2019 to get a full yearly table:
create or replace view def_area_vs_fires_vs_ninos as
with yearly_areas_fires as 
(select year, sum(deforested_area) as area, sum(firespots) as firespots from def_area_vs_fires
	group by "year" 
	order by "year")
select yearly_areas_fires.year, yearly_areas_fires.area, yearly_areas_fires.firespots, phenomenon, severity, dfvns.severity_numerical   from yearly_areas_fires
	inner join def_fires_vs_ninos_sev dfvns on yearly_areas_fires.year = dfvns.year;

--check the view
select * from def_area_vs_fires_vs_ninos;


--THE VIEWS CREATED ALONG THE WAY WILL NOW BE EXPORTED TO .csv (IN DBEAVER)
--SOME WILL BE USED AS INPUT FOR TABLEAU




