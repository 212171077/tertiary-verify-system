package com.tertiary.verify.service;

import com.tertiary.verify.data_model.model.beans.MonthlyStatsResponse;
import com.tertiary.verify.data_model.model.beans.StatisticCountResponse;
import com.tertiary.verify.data_model.model.beans.StatisticRequest;
import com.tertiary.verify.data_model.model.entities.Statistic;
import com.tertiary.verify.data_model.model.repositories.StatisticRepository;
import com.tertiary.verify.framework.AbstractService;
import java.text.ParseException;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Calendar;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.util.List;
import java.util.Locale;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.stereotype.Service;

@Service
public class StatisticService extends AbstractService {
  @Autowired private StatisticRepository repository;

  @CacheEvict(value = "statistics", allEntries = true)
  public void saveStatistic(Statistic statistic) {
    if (statistic.getId() == null) {
      statistic.setCreateDate(new Date());
    }
    repository.save(statistic);
  }

  @CacheEvict(value = "statistics", allEntries = true)
  public void saveStatistic(StatisticRequest request) {
    Statistic statistic = new Statistic();

    statistic.setEchoRef(request.getEchoRef());
    statistic.setDescription(request.getDescription());
    statistic.setChannel(request.getChannel());
    statistic.setTitle(request.getTitle());
    statistic.setDeleted(false);
    saveStatistic(statistic);
  }

  public List<StatisticCountResponse> countByTitleForDay(String date) {
    try {
      if (date == null || !date.matches("\\d{2}-\\d{2}-\\d{4}")) {
        throw new ParseException("Invalid date format", 0);
      }
      SimpleDateFormat format = new SimpleDateFormat("dd-MM-yyyy", Locale.ENGLISH);
      format.setLenient(false);
      Date start = format.parse(date);
      Calendar end = Calendar.getInstance();
      end.setTime(start);
      end.add(Calendar.DATE, 1);
      return repository.countByTitleForDay(start, end.getTime());
    } catch (ParseException e) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Expected a valid dd-MM-yyyy date");
    }
  }

  public List<StatisticCountResponse> countByTitleForMonth(int month) {
    if (month < 1 || month > 12) {
      throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Month must be 1–12");
    }
    return repository.countByTitleForMonth(month, Calendar.getInstance().get(Calendar.YEAR));
  }

  public List<StatisticCountResponse> countByTitleForYear(int year) {
    return repository.countByTitleForYear(year);
  }

  public List<MonthlyStatsResponse> getMonthlyDataForYear(int year) {
    return repository.getMonthlyDataForYear(year);
  }
}
