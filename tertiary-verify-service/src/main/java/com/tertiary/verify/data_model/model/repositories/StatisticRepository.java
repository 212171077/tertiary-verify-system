package com.tertiary.verify.data_model.model.repositories;

import com.tertiary.verify.data_model.model.beans.MonthlyStatsResponse;
import com.tertiary.verify.data_model.model.beans.StatisticCountResponse;
import com.tertiary.verify.data_model.model.entities.Statistic;
import java.util.Date;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface StatisticRepository extends JpaRepository<Statistic, Long> {
  @Query(
      "SELECT new com.tertiary.verify.data_model.model.beans.StatisticCountResponse(s.title, COUNT(s)) FROM Statistic s WHERE s.createDate >= :start AND s.createDate < :end AND s.deleted = false GROUP BY s.title")
  List<StatisticCountResponse> countByTitleForDay(@Param("start") Date start, @Param("end") Date end);

  @Query(
      "SELECT new com.tertiary.verify.data_model.model.beans.StatisticCountResponse(s.title, COUNT(s)) FROM Statistic s WHERE MONTH(s.createDate) = :month AND YEAR(s.createDate) = :year AND s.deleted = false GROUP BY s.title")
  List<StatisticCountResponse> countByTitleForMonth(@Param("month") int month, @Param("year") int year);

  @Query(
      "SELECT new com.tertiary.verify.data_model.model.beans.StatisticCountResponse(s.title, COUNT(s)) FROM Statistic s WHERE YEAR(s.createDate) = :year AND s.deleted = false GROUP BY s.title")
  List<StatisticCountResponse> countByTitleForYear(@Param("year") int year);

  @Query(
      "SELECT new com.tertiary.verify.data_model.model.beans.MonthlyStatsResponse(MONTH(s.createDate), s.title, COUNT(s.id)) FROM Statistic s WHERE YEAR(s.createDate) = :year AND s.deleted = false GROUP BY MONTH(s.createDate), s.title")
  List<MonthlyStatsResponse> getMonthlyDataForYear(@Param("year") int year);
}
